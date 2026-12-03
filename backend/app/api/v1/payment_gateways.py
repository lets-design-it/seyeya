"""Gateway-facing Seyeya Pay endpoints."""

import json
import re
import uuid
from datetime import datetime
from decimal import Decimal
from typing import Any, Dict, Optional

from fastapi import APIRouter, Body, Depends, Header, HTTPException, Request, Response, status as http_status
from pydantic import BaseModel, Field, model_validator
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import get_current_user
from app.core.tricsoftpay import (
    SEYEYA_PAY_API_KEY_ID,
    SEYEYA_PAY_API_SECRET,
    get_seyeya_pay_config,
    verify_seyeya_pay_webhook_signature,
)
from app.db.database import get_db
from app.models import Customer, Payment, PaymentRefund, PaymentTransaction, PaymentWebhookEvent
from app.services.tricsoftpay import SeyeyaPayGateway

import logging

logger = logging.getLogger(__name__)

SECRET_KEYS = re.compile(r"(?i)(authorization|cookie|signature|secret|token|password|api[_-]?key)")


def redact_webhook_json(raw_body: bytes) -> tuple[dict, str]:
    """Parse and redact known secret fields while retaining an auditable sanitized payload."""
    text = raw_body.decode("utf-8", errors="replace")
    try:
        payload = json.loads(text)
    except json.JSONDecodeError:
        return {}, text[:10000]

    def redact(value: Any) -> Any:
        if isinstance(value, dict):
            return {
                key: "[REDACTED]" if SECRET_KEYS.search(str(key)) else redact(child)
                for key, child in value.items()
            }
        if isinstance(value, list):
            return [redact(child) for child in value]
        return value

    sanitized = redact(payload) if isinstance(payload, dict) else {}
    raw_payload = json.dumps(sanitized, ensure_ascii=False)[:10000]
    return sanitized if isinstance(sanitized, dict) else {}, raw_payload


def redact_webhook_headers(request: Request) -> dict:
    """Return request headers with authorization and signature values redacted."""
    return {
        str(key).lower(): "[REDACTED]" if SECRET_KEYS.search(str(key)) else value
        for key, value in request.headers.items()
    }


router = APIRouter(prefix="/api/v1/payment-gateways", tags=["payment-gateways"])


class GatewayCollectRequest(BaseModel):
    provider_code: str = Field(..., description="Provider identifier: mtn_ug, airtel_ug or card_collections")
    amount: int = Field(..., gt=0, description="Amount to collect in the smallest currency unit")
    external_id: Optional[str] = Field(default=None, min_length=1, description="Optional unique external reference for the transaction")
    customer_phone: Optional[str] = None
    customer_email: Optional[str] = None
    customer_first_name: Optional[str] = None
    customer_second_name: Optional[str] = None
    customer_city: Optional[str] = None
    customer_country: Optional[str] = None
    customer_state: Optional[str] = None
    currency: Optional[str] = None
    description: Optional[str] = None
    customer_id: Optional[int] = None
    payment_id: Optional[int] = None

    @model_validator(mode="after")
    def normalize_placeholder_values(self):
        for field_name in (
            "external_id",
            "customer_phone",
            "customer_email",
            "customer_first_name",
            "customer_second_name",
            "customer_city",
            "customer_country",
            "customer_state",
            "currency",
            "description",
        ):
            value = getattr(self, field_name, None)
            if value is not None:
                normalized = str(value).strip()
                setattr(self, field_name, None if not normalized or normalized.lower() == "string" else normalized)

        for field_name in ("customer_id", "payment_id"):
            value = getattr(self, field_name, None)
            if value is not None and (value <= 0 or str(value).strip().lower() in {"", "string"}):
                setattr(self, field_name, None)
        return self


class GatewayDisbursementRequest(BaseModel):
    provider_code: str = Field(..., description="Recipient provider code: mtn_ug or airtel_ug")
    amount: int = Field(..., gt=0, description="Disbursement amount in whole UGX")
    customer_phone: Optional[str] = Field(default=None, description="Recipient phone number in digits, e.g. 256700000000")
    external_id: str = Field(..., min_length=1, description="Unique ID for this disbursement")
    description: Optional[str] = None
    recipient_name: Optional[str] = Field(default=None, min_length=1)
    recipient_phone: Optional[str] = Field(default=None, min_length=1)

    @staticmethod
    def _normalize_phone(value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        normalized = value.strip().replace(" ", "")
        if not normalized:
            return None
        if not normalized.isdigit():
            raise ValueError("Phone number must contain digits only")
        if not normalized.startswith("256"):
            raise ValueError("Phone number must start with country code 256")
        return normalized

    @model_validator(mode="after")
    def validate_disbursement_payload(self):
        self.provider_code = str(self.provider_code).strip().lower()
        allowed_providers = {"mtn_ug", "airtel_ug"}
        if self.provider_code not in allowed_providers:
            raise ValueError("Disbursements currently support mtn_ug or airtel_ug")

        normalized_external_id = str(self.external_id).strip()
        if not normalized_external_id or normalized_external_id.lower() in {"string", "null", "none", "undefined"}:
            raise ValueError("external_id is required")
        self.external_id = normalized_external_id

        if not self.customer_phone and not self.recipient_phone:
            raise ValueError("customer_phone is required")

        self.customer_phone = self._normalize_phone(self.customer_phone or self.recipient_phone)
        if self.recipient_phone:
            self.recipient_phone = self._normalize_phone(self.recipient_phone)
        return self


class GatewayFeeRequest(BaseModel):
    provider_code: str = Field(...)
    amount: int = Field(..., gt=0)
    transaction_type: str = Field(default="collection")


class GatewayRefundRequest(BaseModel):
    payment_id: str = Field(..., min_length=1, description="Original TricsoftPay collection payment UUID")
    amount: Optional[int] = Field(default=None, gt=0, description="Optional partial refund amount; omit for full remaining refund")
    reason: Optional[str] = None
    external_id: Optional[str] = None


class GatewayStatusRequest(BaseModel):
    payment_id: str = Field(..., min_length=1, description="TricsoftPay payment identifier returned by a collection or disbursement request")


class GatewayPaymentLinkRequest(BaseModel):
    amount: int = Field(..., gt=0)
    currency: str = Field(..., min_length=3, max_length=5)
    description: str = Field(..., min_length=1)
    external_id: str = Field(..., min_length=1)
    customer_email: Optional[str] = None
    redirect_url: Optional[str] = None


class GatewayUssdRequest(BaseModel):
    provider_code: str = Field(...)
    amount: int = Field(..., gt=0)
    external_id: str = Field(..., min_length=1)
    customer_phone: Optional[str] = None
    description: Optional[str] = None


def get_tricsoftpay_credentials(
    authorization: Optional[str] = Header(default=None, alias="Authorization"),
) -> tuple[str, str]:
    """Use TRICSOFTPAY_API_KEY_ID and TRICSOFTPAY_API_SECRET, or an ApiKey header override."""
    if authorization:
        normalized_authorization = authorization.strip()
        if normalized_authorization.lower() in {"", "string", "bearer", "apikey"}:
            normalized_authorization = ""

        if normalized_authorization:
            scheme, _, credentials = normalized_authorization.partition(" ")
            if scheme.lower() == "bearer":
                normalized_authorization = ""

        if normalized_authorization:
            scheme, _, credentials = normalized_authorization.partition(" ")
            if scheme.lower() != "apikey" or ":" not in credentials:
                raise HTTPException(status_code=http_status.HTTP_401_UNAUTHORIZED, detail="Authorization must use ApiKey key_id:api_secret")

            api_key_id, api_secret = credentials.split(":", 1)
            api_key_id = api_key_id.strip()
            api_secret = api_secret.strip()
            if not api_key_id or not api_secret:
                raise HTTPException(status_code=http_status.HTTP_401_UNAUTHORIZED, detail="Invalid TricsoftPay ApiKey credentials")
            return api_key_id, api_secret

    if not SEYEYA_PAY_API_KEY_ID or not SEYEYA_PAY_API_SECRET:
        raise HTTPException(status_code=http_status.HTTP_500_INTERNAL_SERVER_ERROR, detail="TricsoftPay credentials are not configured")
    return SEYEYA_PAY_API_KEY_ID, SEYEYA_PAY_API_SECRET


def create_gateway_client(credentials: tuple[str, str]) -> SeyeyaPayGateway:
    api_key_id, api_secret = credentials
    return SeyeyaPayGateway(api_key_id=api_key_id, api_secret=api_secret)


@router.get("/config")
async def get_gateway_config(credentials: tuple[str, str] = Depends(get_tricsoftpay_credentials)) -> Dict[str, Any]:
    """Return the active gateway configuration without exposing secrets."""
    del credentials
    return get_seyeya_pay_config()


@router.get("/methods")
async def list_payment_methods(credentials: tuple[str, str] = Depends(get_tricsoftpay_credentials)) -> Dict[str, Any]:
    """List the supported provider codes for gateway collections."""
    del credentials
    config = get_seyeya_pay_config()
    return {
        "environment": config["environment"],
        "base_url": config["base_url"],
        "providers": config["supported_providers"],
    }


@router.post("/collect")
async def collect_with_gateway(
    payload: GatewayCollectRequest = Body(...),
    credentials: tuple[str, str] = Depends(get_tricsoftpay_credentials),
    db: AsyncSession = Depends(get_db),
) -> Dict[str, Any]:
    """Create and persist a pending collection transaction."""

    external_id = payload.external_id.strip()
    existing = await db.execute(
        select(PaymentTransaction).where(PaymentTransaction.external_id == external_id)
    )
    if existing.scalar_one_or_none() is not None:
        raise HTTPException(status_code=http_status.HTTP_409_CONFLICT, detail="A collection with this external_id already exists")

    if payload.customer_id is not None:
        customer = await db.get(Customer, payload.customer_id)
        if customer is None:
            raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail="customer_id does not exist")

    if payload.payment_id is not None:
        payment = await db.get(Payment, payload.payment_id)
        if payment is None:
            raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail="payment_id does not exist")

    transaction = PaymentTransaction(
        external_id=external_id,
        provider="tricsoftpay",
        customer_id=payload.customer_id,
        payment_id=payload.payment_id,
        payment_method="mobile_money" if payload.provider_code != "card_collections" else "card",
        amount=Decimal(str(payload.amount)),
        currency=payload.currency or "UGX",
        status="pending",
        provider_response={},
    )
    db.add(transaction)

    gateway = None
    try:
        gateway = create_gateway_client(credentials)
        response = await gateway.create_collection(
            provider_code=payload.provider_code,
            amount=payload.amount,
            external_id=external_id,
            customer_phone=payload.customer_phone,
            customer_email=payload.customer_email,
            customer_first_name=payload.customer_first_name,
            customer_second_name=payload.customer_second_name,
            customer_city=payload.customer_city,
            customer_country=payload.customer_country,
            customer_state=payload.customer_state,
            currency=payload.currency,
            description=payload.description,
        )
        payment_id = gateway._extract_payment_id(response) if isinstance(response, dict) else None
        transaction.provider_payment_id = str(payment_id) if payment_id else None
        transaction.status = "pending"
        transaction.provider_response = response
        await db.commit()
        await db.refresh(transaction)
        if isinstance(response, dict):
            response.setdefault("external_id", external_id)
            response["backend_status"] = "pending"
            response["confirmed_by_backend"] = False
            response["allow_frontend_success"] = False
        return response
    except TimeoutError as exc:
        await db.rollback()
        transaction.status = "failed"
        transaction.failure_reason = str(exc)
        db.add(transaction)
        await db.commit()
        raise HTTPException(status_code=http_status.HTTP_504_GATEWAY_TIMEOUT, detail=str(exc)) from exc
    except ConnectionError as exc:
        await db.rollback()
        transaction.status = "failed"
        transaction.failure_reason = str(exc)
        db.add(transaction)
        await db.commit()
        raise HTTPException(status_code=http_status.HTTP_502_BAD_GATEWAY, detail=str(exc)) from exc
    except ValueError as exc:
        await db.rollback()
        transaction.status = "failed"
        transaction.failure_reason = str(exc)
        db.add(transaction)
        await db.commit()
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    except Exception as exc:
        await db.rollback()
        transaction.status = "failed"
        transaction.failure_reason = "Unexpected gateway initiation failure"
        db.add(transaction)
        await db.commit()
        raise HTTPException(status_code=http_status.HTTP_502_BAD_GATEWAY, detail="Seyeya Pay gateway error") from exc


@router.get("/transactions")
async def list_gateway_transactions(
    page: int = 1,
    page_size: int = 25,
    limit: Optional[int] = None,
    offset: int = 0,
    status: Optional[str] = None,
    transaction_status: Optional[str] = None,
    external_id: Optional[str] = None,
    credentials: tuple[str, str] = Depends(get_tricsoftpay_credentials),
) -> Dict[str, Any]:
    """List transactions directly from TricsoftPay with paginated provider data."""
    if page < 1:
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail="page must be greater than or equal to 1")
    if page_size < 1:
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail="page_size must be greater than or equal to 1")
    if offset < 0:
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail="offset must be greater than or equal to 0")

    gateway = create_gateway_client(credentials)
    try:
        if limit is not None:
            page_size = limit
        if offset:
            page = (offset // page_size) + 1

        effective_status = status or transaction_status
        if effective_status:
            effective_status = effective_status.strip().lower()

        return await gateway.list_transactions(
            page=page,
            page_size=page_size,
            status=effective_status,
            external_id=external_id,
        )
    except TimeoutError as exc:
        raise HTTPException(status_code=http_status.HTTP_504_GATEWAY_TIMEOUT, detail=str(exc)) from exc
    except ConnectionError as exc:
        raise HTTPException(status_code=http_status.HTTP_502_BAD_GATEWAY, detail=str(exc)) from exc
    except ValueError as exc:
        message = str(exc)
        if "internal error" in message.lower() or "transaction service" in message.lower():
            raise HTTPException(status_code=http_status.HTTP_502_BAD_GATEWAY, detail=message) from exc
        if "authentication failed" in message.lower():
            raise HTTPException(status_code=http_status.HTTP_401_UNAUTHORIZED, detail=message) from exc
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail=message) from exc
    finally:
        await gateway.close()


@router.get("/transactions/{payment_id}")
async def get_gateway_transaction(
    payment_id: str,
    credentials: tuple[str, str] = Depends(get_tricsoftpay_credentials),
    db: AsyncSession = Depends(get_db),
) -> Dict[str, Any]:
    """Retrieve read-only provider details for a provider or local payment identifier."""
    normalized_payment_id = (payment_id or "").strip()
    if not normalized_payment_id or normalized_payment_id.lower() in {"string", "null", "none", "undefined"}:
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail="payment_id is required")

    resolved_payment_id = normalized_payment_id
    local_transaction = await db.execute(
        select(PaymentTransaction).where(
            (PaymentTransaction.provider_payment_id == normalized_payment_id)
            | (PaymentTransaction.external_id == normalized_payment_id)
        )
    )
    transaction = local_transaction.scalar_one_or_none()

    if transaction is None and normalized_payment_id.isdigit():
        local_transaction = await db.execute(
            select(PaymentTransaction).where(PaymentTransaction.id == int(normalized_payment_id))
        )
        transaction = local_transaction.scalar_one_or_none()

    if transaction is not None and transaction.provider_payment_id:
        resolved_payment_id = str(transaction.provider_payment_id)

    gateway = create_gateway_client(credentials)
    try:
        return await gateway.get_payment(resolved_payment_id)
    except TimeoutError as exc:
        raise HTTPException(status_code=http_status.HTTP_504_GATEWAY_TIMEOUT, detail=str(exc)) from exc
    except ConnectionError as exc:
        raise HTTPException(status_code=http_status.HTTP_502_BAD_GATEWAY, detail=str(exc)) from exc
    except ValueError as exc:
        message = str(exc)
        if "authentication failed" in message.lower():
            raise HTTPException(status_code=http_status.HTTP_401_UNAUTHORIZED, detail=message) from exc
        if "endpoint not found" in message.lower():
            raise HTTPException(status_code=http_status.HTTP_404_NOT_FOUND, detail=message) from exc
        if "internal error" in message.lower() or "transaction service" in message.lower():
            raise HTTPException(status_code=http_status.HTTP_502_BAD_GATEWAY, detail=message) from exc
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail=message) from exc
    finally:
        await gateway.close()


@router.post("/status")
@router.post("/transactions/status")
async def get_gateway_transaction_status(
    payload: GatewayStatusRequest = Body(...),
    credentials: tuple[str, str] = Depends(get_tricsoftpay_credentials),
    db: AsyncSession = Depends(get_db),
) -> Dict[str, Any]:
    """Return a frontend-safe status and reconcile a terminal provider result."""
    try:
        gateway = create_gateway_client(credentials)
        response = await gateway.check_transaction_status(payload.payment_id)

        result = await db.execute(
            select(PaymentTransaction).where(PaymentTransaction.provider_payment_id == str(payload.payment_id))
        )
        transaction = result.scalar_one_or_none()

        if transaction is not None:
            provider_status = str(response.get("status", "pending")).strip().lower()
            if provider_status not in {"pending", "success", "failed"}:
                provider_status = "pending"

            event_type = "collection"
            if transaction.external_id.lower().startswith("refund-"):
                event_type = "refund"
            elif transaction.external_id.lower().startswith("disburse-"):
                event_type = "disbursement"

            if provider_status in {"success", "failed"}:
                await apply_terminal_payment_state(db, transaction, event_type, provider_status, response)
            await db.commit()

        return {
            **response,
            "backend_status": transaction.status if transaction is not None else str(response.get("status", "pending")),
            "confirmed_by_backend": bool(transaction is not None and transaction.status in {"success", "failed"}),
            "allow_frontend_success": bool(transaction is not None and transaction.status == "success"),
        }
    except ValueError as exc:
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc


@router.post("/disburse", status_code=http_status.HTTP_201_CREATED)
@router.post("/disbursements", status_code=http_status.HTTP_201_CREATED)
async def create_gateway_disbursement(
    payload: GatewayDisbursementRequest = Body(...),
    credentials: tuple[str, str] = Depends(get_tricsoftpay_credentials),
    db: AsyncSession = Depends(get_db),
) -> Dict[str, Any]:
    """Send funds to a recipient using the TricsoftPay disbursement API."""

    external_id = payload.external_id.strip()

    existing = await db.execute(
        select(PaymentTransaction).where(PaymentTransaction.external_id == external_id)
    )
    if existing.scalar_one_or_none() is not None:
        raise HTTPException(status_code=http_status.HTTP_409_CONFLICT, detail="A disbursement with this external_id already exists")

    transaction = PaymentTransaction(
        external_id=external_id,
        provider="tricsoftpay",
        user_id=None,
        payment_method="mobile_money",
        amount=Decimal(str(payload.amount)),
        currency="UGX",
        status="pending",
        provider_response={},
    )
    db.add(transaction)

    gateway = None
    try:
        gateway = create_gateway_client(credentials)
        provider_response = await gateway.create_disbursement(
            provider_code=payload.provider_code,
            amount=payload.amount,
            external_id=external_id,
            customer_phone=payload.customer_phone,
            recipient_name=payload.recipient_name,
            recipient_phone=payload.recipient_phone,
            description=payload.description,
        )
        payment_id = gateway._extract_payment_id(provider_response) if isinstance(provider_response, dict) else None
        transaction.provider_response = provider_response
        transaction.status = "pending"
        transaction.provider_payment_id = str(payment_id) if payment_id else None
        await db.commit()
        await db.refresh(transaction)
        provider_response.setdefault("backend_status", "pending")
        provider_response.setdefault("confirmed_by_backend", False)
        provider_response.setdefault("allow_frontend_success", False)
        return provider_response
    except TimeoutError as exc:
        transaction.status = "failed"
        transaction.failure_reason = str(exc)
        await db.commit()
        raise HTTPException(status_code=http_status.HTTP_504_GATEWAY_TIMEOUT, detail=str(exc)) from exc
    except ConnectionError as exc:
        transaction.status = "failed"
        transaction.failure_reason = str(exc)
        await db.commit()
        raise HTTPException(status_code=http_status.HTTP_502_BAD_GATEWAY, detail=str(exc)) from exc
    except ValueError as exc:
        transaction.status = "failed"
        transaction.failure_reason = str(exc)
        await db.commit()
        message = str(exc).lower()
        if "permission" in message or "kyc" in message or "whitelist" in message:
            raise HTTPException(status_code=http_status.HTTP_403_FORBIDDEN, detail=str(exc)) from exc
        if "authentication failed" in message:
            raise HTTPException(status_code=http_status.HTTP_401_UNAUTHORIZED, detail=str(exc)) from exc
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    except Exception as exc:
        transaction.status = "failed"
        transaction.failure_reason = "Unexpected gateway initiation failure"
        await db.commit()
        raise HTTPException(status_code=http_status.HTTP_502_BAD_GATEWAY, detail="Seyeya Pay gateway error") from exc
    finally:
        if gateway is not None:
            await gateway.close()


@router.post("/fees/calculate")
async def calculate_gateway_fee(
    payload: GatewayFeeRequest = Body(...),
    credentials: tuple[str, str] = Depends(get_tricsoftpay_credentials),
) -> Dict[str, Any]:
    """Calculate collection or disbursement fees before submission."""
    try:
        gateway = create_gateway_client(credentials)
        return await gateway.calculate_fee(
            provider_code=payload.provider_code,
            amount=payload.amount,
            transaction_type=payload.transaction_type,
        )
    except ValueError as exc:
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc


@router.post("/refunds")
async def refund_gateway_payment(
    payload: GatewayRefundRequest = Body(...),
    credentials: tuple[str, str] = Depends(get_tricsoftpay_credentials),
    db: AsyncSession = Depends(get_db),
) -> Dict[str, Any]:
    """Return an eligible payment using the Seyeya Pay refund API."""

    external_id = (payload.external_id or f"refund-{payload.payment_id}-{uuid.uuid4().hex}").strip()
    existing = await db.execute(
        select(PaymentTransaction).where(PaymentTransaction.external_id == external_id)
    )
    if existing.scalar_one_or_none() is not None:
        raise HTTPException(status_code=http_status.HTTP_409_CONFLICT, detail="A refund with this external_id already exists")

    original = await db.execute(select(Payment).where(Payment.payment_reference == payload.payment_id))
    original_payment = original.scalar_one_or_none()

    transaction = PaymentTransaction(
        external_id=external_id,
        provider="tricsoftpay",
        payment_id=original_payment.payment_id if original_payment is not None else None,
        payment_method="mobile_money",
        amount=Decimal(str(payload.amount or (original_payment.amount_paid if original_payment is not None else 0))),
        currency=original_payment.currency if original_payment is not None else "UGX",
        status="pending",
        provider_response={},
    )
    db.add(transaction)

    refund_record = None
    if original_payment is not None:
        refund_record = PaymentRefund(
            payment_id=original_payment.payment_id,
            refund_amount=Decimal(str(payload.amount or original_payment.amount_paid)),
            reason=payload.reason,
            status="Pending",
        )
        db.add(refund_record)

    gateway = None
    try:
        gateway = create_gateway_client(credentials)
        response = await gateway.refund_payment(
            payment_id=payload.payment_id,
            amount=payload.amount,
            reason=payload.reason,
            external_id=external_id,
        )
        provider_payment_id = gateway._extract_payment_id(response) if isinstance(response, dict) else None
        transaction.provider_payment_id = str(provider_payment_id) if provider_payment_id else None
        transaction.status = "pending"
        transaction.provider_response = response
        await db.commit()
        await db.refresh(transaction)
        return response
    except TimeoutError as exc:
        transaction.status = "failed"
        transaction.failure_reason = str(exc)
        await db.commit()
        raise HTTPException(status_code=http_status.HTTP_504_GATEWAY_TIMEOUT, detail=str(exc)) from exc
    except ConnectionError as exc:
        transaction.status = "failed"
        transaction.failure_reason = str(exc)
        await db.commit()
        raise HTTPException(status_code=http_status.HTTP_502_BAD_GATEWAY, detail=str(exc)) from exc
    except ValueError as exc:
        transaction.status = "failed"
        transaction.failure_reason = str(exc)
        await db.commit()
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    except Exception as exc:
        transaction.status = "failed"
        transaction.failure_reason = "Unexpected gateway initiation failure"
        await db.commit()
        raise HTTPException(status_code=http_status.HTTP_502_BAD_GATEWAY, detail="Seyeya Pay gateway error") from exc


@router.post("/payment-links")
async def create_gateway_payment_link(
    payload: GatewayPaymentLinkRequest = Body(...),
    credentials: tuple[str, str] = Depends(get_tricsoftpay_credentials),
) -> Dict[str, Any]:
    """Create a hosted payment link for a customer."""
    try:
        gateway = create_gateway_client(credentials)
        return await gateway.create_payment_link(
            amount=payload.amount,
            currency=payload.currency,
            description=payload.description,
            external_id=payload.external_id,
            customer_email=payload.customer_email,
            redirect_url=payload.redirect_url,
        )
    except ValueError as exc:
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc


@router.post("/ussd")
async def create_gateway_ussd(
    payload: GatewayUssdRequest = Body(...),
    credentials: tuple[str, str] = Depends(get_tricsoftpay_credentials),
) -> Dict[str, Any]:
    """Create a USSD payment flow for feature-phone customers."""
    try:
        gateway = create_gateway_client(credentials)
        return await gateway.create_ussd_code(
            provider_code=payload.provider_code,
            amount=payload.amount,
            external_id=payload.external_id,
            customer_phone=payload.customer_phone,
            description=payload.description,
        )
    except ValueError as exc:
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc


@router.post("/webhooks/verify")
async def verify_gateway_webhook(
    request: Request,
    signature: Optional[str] = Header(default=None, alias="x-webhook-signature", description="HMAC-SHA256 signature of the exact raw request body"),
) -> Dict[str, Any]:
    """Validate a Seyeya Pay webhook using the raw request body and HMAC signature."""
    raw_body = await request.body()
    signature, received_header_names = resolve_webhook_signature(request, signature)

    if not signature:
        logger.warning(
            "TricsoftPay webhook rejected: missing signature header; received_headers=%s",
            received_header_names,
        )
        raise HTTPException(status_code=http_status.HTTP_401_UNAUTHORIZED, detail="Missing webhook signature")

    if not verify_seyeya_pay_webhook_signature(raw_body, signature):
        logger.warning(
            "TricsoftPay webhook rejected: invalid or unsupported x-webhook-signature encoding (length=%s)",
            len(signature),
        )
        raise HTTPException(status_code=http_status.HTTP_401_UNAUTHORIZED, detail="Invalid webhook signature")

    try:
        payload = json.loads(raw_body.decode("utf-8") or "{}")
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail="Invalid JSON webhook payload") from exc
    if not isinstance(payload, dict):
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail="Invalid payload")

    external_id, status_value, event_type = extract_webhook_fields(payload)
    if not external_id or status_value not in {"success", "failed"}:
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail="Invalid payload")

    external_id = str(external_id).strip()
    return {"received": True, "verified": True, "external_id": external_id, "status": status_value}


@router.post("/webhooks")
async def handle_gateway_webhook(
    request: Request,
    signature: Optional[str] = Header(default=None, alias="x-webhook-signature", description="HMAC-SHA256 signature of the exact raw request body"),
    db: AsyncSession = Depends(get_db),
) -> Dict[str, Any]:
    """Accept a verified TricsoftPay webhook and apply terminal status once."""
    raw_body = await request.body()
    signature, received_header_names = resolve_webhook_signature(request, signature)

    if not signature:
        logger.warning(
            "TricsoftPay webhook rejected: missing signature header; received_headers=%s",
            received_header_names,
        )
        raise HTTPException(status_code=http_status.HTTP_401_UNAUTHORIZED, detail="Missing webhook signature")
    if not verify_seyeya_pay_webhook_signature(raw_body, signature):
        logger.warning(
            "TricsoftPay webhook rejected: invalid or unsupported x-webhook-signature encoding (length=%s)",
            len(signature),
        )
        raise HTTPException(status_code=http_status.HTTP_401_UNAUTHORIZED, detail="Invalid webhook signature")

    try:
        payload = json.loads(raw_body.decode("utf-8") or "{}")
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail="Invalid JSON webhook payload") from exc
    if not isinstance(payload, dict):
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail="Invalid payload")

    external_id, status_value, event_type = extract_webhook_fields(payload)
    if not external_id or status_value not in {"success", "failed"}:
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail="Invalid payload")

    external_id = str(external_id).strip()

    event_reference = f"{external_id}:{status_value}"
    logger.info(
        "TricsoftPay webhook received: external_id=%s status=%s event_type=%s",
        external_id,
        status_value,
        event_type,
    )

    transaction_result = await db.execute(
        select(PaymentTransaction).where(PaymentTransaction.external_id == external_id)
    )
    transaction = transaction_result.scalar_one_or_none()
    if transaction is None:
        provider_result = await db.execute(
            select(PaymentTransaction).where(PaymentTransaction.provider_payment_id == external_id)
        )
        transaction = provider_result.scalar_one_or_none()

    if event_type in {"collection", "payment", "transaction"}:
        if external_id.lower().startswith("refund-"):
            event_type = "refund"
        elif external_id.lower().startswith("disburse-"):
            event_type = "disbursement"

    sanitized_payload, raw_payload = redact_webhook_json(raw_body)
    event = PaymentWebhookEvent(
        provider="tricsoftpay",
        event_reference=event_reference,
        event_type=event_type,
        payload=sanitized_payload,
        raw_payload=raw_payload,
        headers=redact_webhook_headers(request),
        external_id=external_id,
        status=status_value,
        signature_verified=True,
        signature_valid=True,
        http_response_code=200,
        processing_status="processing",
    )

    try:
        db.add(event)
        await db.flush()
    except IntegrityError:
        await db.rollback()
        return {
            "received": True,
            "verified": True,
            "external_id": external_id,
            "status": status_value,
            "duplicate": True,
        }

    try:
        if transaction is not None:
            await apply_terminal_payment_state(db, transaction, event_type, status_value, payload)

        event.processing_status = "processed"
        event.processed_at = datetime.utcnow()
        await db.commit()
        logger.info(
            "TricsoftPay webhook processed: external_id=%s status=%s event_type=%s local_transaction_updated=%s",
            external_id,
            status_value,
            event_type,
            transaction is not None,
        )
    except Exception:
        await db.rollback()
        logger.exception("Failed to process TricsoftPay webhook: event_reference=%s", event_reference)
        raise HTTPException(
            status_code=http_status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Temporary webhook processing failure",
        )

    return {
        "received": True,
        "verified": True,
        "external_id": external_id,
        "status": status_value,
        "local_transaction_updated": transaction is not None,
    }


@router.get("/webhooks/events")
async def list_gateway_webhook_events(
    external_id: Optional[str] = None,
    limit: int = 50,
    db: AsyncSession = Depends(get_db),
) -> Dict[str, Any]:
    """List redacted webhook audit records for operators and diagnostics."""
    limit = min(max(limit, 1), 200)
    statement = select(PaymentWebhookEvent).order_by(PaymentWebhookEvent.received_at.desc()).limit(limit)
    if external_id:
        statement = select(PaymentWebhookEvent).where(
            PaymentWebhookEvent.external_id == external_id.strip()
        ).order_by(PaymentWebhookEvent.received_at.desc()).limit(limit)

    result = await db.execute(statement)
    events = result.scalars().all()
    return {
        "count": len(events),
        "events": [
            {
                "event_reference": event.event_reference,
                "event_type": event.event_type,
                "external_id": event.external_id,
                "status": event.status,
                "signature_valid": event.signature_valid,
                "processing_status": event.processing_status,
                "processing_error": event.processing_error,
                "received_at": event.received_at.isoformat() if event.received_at else None,
                "processed_at": event.processed_at.isoformat() if event.processed_at else None,
            }
            for event in events
        ],
    }


def extract_webhook_fields(payload: Dict[str, Any]) -> tuple[Optional[str], Optional[str], str]:
    """Extract the documented TricsoftPay webhook fields exactly."""
    data = payload.get("data")
    if not isinstance(data, dict):
        return None, None, "collection"

    external_id = data.get("external_id")
    status_value = data.get("status")

    normalized_external_id = str(external_id).strip() if external_id not in (None, "", " ") else None
    normalized_status = status_value if isinstance(status_value, str) and status_value in {"success", "failed"} else None

    if normalized_status not in {"success", "failed"}:
        normalized_status = None

    event_type = "collection"
    if normalized_external_id:
        if normalized_external_id.lower().startswith("refund-"):
            event_type = "refund"
        elif normalized_external_id.lower().startswith("disburse-"):
            event_type = "disbursement"

    return normalized_external_id, normalized_status, event_type


async def apply_terminal_payment_state(
    db: AsyncSession,
    transaction: PaymentTransaction,
    event_type: str,
    status_value: str,
    payload: Dict[str, Any],
) -> bool:
    """Apply a verified terminal status exactly once to local payment records."""
    if status_value not in {"success", "failed"}:
        return False

    changed = transaction.status != status_value
    transaction.status = status_value
    transaction.provider_response = payload

    if status_value == "success":
        transaction.confirmed_at = datetime.utcnow()
        transaction.failure_reason = None
    else:
        transaction.failure_reason = str(payload.get("failure_reason") or payload.get("message") or "Payment failed")

    if event_type == "refund" and transaction.payment_id:
        refunds_result = await db.execute(select(PaymentRefund).where(PaymentRefund.payment_id == transaction.payment_id))
        for refund_record in refunds_result.scalars().all():
            if refund_record.status.lower() == "pending":
                refund_record.status = "Processed" if status_value == "success" else "Failed"
                refund_record.processed_at = datetime.utcnow()
                db.add(refund_record)

        payment_result = await db.execute(select(Payment).where(Payment.payment_id == transaction.payment_id))
        payment = payment_result.scalar_one_or_none()
        if payment is not None:
            payment.payment_status = "Refunded" if status_value == "success" else payment.payment_status
            payment.gateway_response = json.dumps(payload)
            db.add(payment)

    elif event_type == "collection" and status_value == "success" and transaction.payment_id:
        payment_result = await db.execute(select(Payment).where(Payment.payment_id == transaction.payment_id))
        payment = payment_result.scalar_one_or_none()
        if payment is not None and payment.payment_status != "Paid":
            payment.payment_status = "Paid"
            payment.verified_at = datetime.utcnow()
            payment.gateway_response = json.dumps(payload)
            db.add(payment)

            if payment.reference_type == "RestaurantOrder":
                from app.models import RestaurantOrder
                result = await db.execute(select(RestaurantOrder).where(RestaurantOrder.order_id == payment.reference_id))
                business_record = result.scalar_one_or_none()
            elif payment.reference_type == "AccommodationReservation":
                from app.models import AccommodationReservation
                result = await db.execute(select(AccommodationReservation).where(AccommodationReservation.reservation_id == payment.reference_id))
                business_record = result.scalar_one_or_none()
            elif payment.reference_type == "ConferenceReservation":
                from app.models import ConferenceReservation
                result = await db.execute(select(ConferenceReservation).where(ConferenceReservation.conference_res_id == payment.reference_id))
                business_record = result.scalar_one_or_none()
            else:
                business_record = None

            if business_record is not None:
                business_record.amount_paid += payment.amount_paid
                business_record.balance_due = business_record.total_amount - business_record.amount_paid
                business_record.payment_status = "Paid" if business_record.balance_due <= 0 else "PartiallyPaid"
                db.add(business_record)

    return changed


def resolve_webhook_signature(request: Request, signature: Optional[str] = None) -> tuple[Optional[str], list[str]]:
    """Resolve only the documented provider signature header; never accept unsigned webhooks."""
    received_names = sorted(str(name).lower() for name in request.headers.keys())
    value = signature or request.headers.get("x-webhook-signature")
    if value is not None and value.strip():
        return value.strip(), received_names
    return None, received_names


@router.get("/local-transactions")
async def list_local_transactions(
    page: int = 1,
    page_size: int = 25,
    status: Optional[str] = None,
    customer_id: Optional[int] = None,
    payment_id: Optional[int] = None,
    external_id: Optional[str] = None,
    reconcile_pending: bool = True,
    credentials: tuple[str, str] = Depends(get_tricsoftpay_credentials),
    db: AsyncSession = Depends(get_db),
) -> Dict[str, Any]:
    """List locally persisted gateway transactions and refresh pending provider statuses."""
    if page < 1:
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail="page must be greater than or equal to 1")
    if page_size < 1 or page_size > 100:
        raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail="page_size must be between 1 and 100")

    normalized_status = status.strip().lower() if status else None
    if normalized_status:
        normalized_status = {
            "successful": "success",
            "succeeded": "success",
            "failure": "failed",
        }.get(normalized_status, normalized_status)
        if normalized_status not in {"pending", "success", "failed"}:
            raise HTTPException(status_code=http_status.HTTP_400_BAD_REQUEST, detail="status must be pending, success, successful, failed, or failure")

    if reconcile_pending:
        pending_result = await db.execute(
            select(PaymentTransaction).where(
                PaymentTransaction.status == "pending",
                PaymentTransaction.provider_payment_id.isnot(None),
            ).order_by(PaymentTransaction.created_at.asc()).limit(100)
        )
        pending_transactions = pending_result.scalars().all()
        gateway = create_gateway_client(credentials)

        try:
            for transaction in pending_transactions:
                try:
                    response = await gateway.check_transaction_status(transaction.provider_payment_id)
                except (TimeoutError, ConnectionError, ValueError):
                    continue

                provider_status = str(response.get("status", "pending")).strip().lower()
                provider_status = {
                    "successful": "success",
                    "succeeded": "success",
                    "paid": "success",
                    "completed": "success",
                    "failure": "failed",
                    "rejected": "failed",
                    "cancelled": "failed",
                }.get(provider_status, provider_status)

                if provider_status not in {"pending", "success", "failed"}:
                    provider_status = "pending"

                event_type = "collection"
                if transaction.external_id.lower().startswith("refund-"):
                    event_type = "refund"
                elif transaction.external_id.lower().startswith("disburse-"):
                    event_type = "disbursement"

                transaction.status = provider_status
                transaction.provider_response = response

                if provider_status == "success":
                    transaction.confirmed_at = datetime.utcnow()
                    transaction.failure_reason = None
                    await apply_terminal_payment_state(
                        db,
                        transaction,
                        event_type,
                        "success",
                        response,
                    )
                elif provider_status == "failed":
                    transaction.failure_reason = str(
                        response.get("failure_reason")
                        or response.get("message")
                        or "Payment failed"
                    )
                    await apply_terminal_payment_state(
                        db,
                        transaction,
                        event_type,
                        "failed",
                        response,
                    )

            await db.commit()
        finally:
            await gateway.close()

    query = select(PaymentTransaction)
    if normalized_status:
        query = query.where(PaymentTransaction.status == normalized_status)
    if customer_id is not None:
        query = query.where(PaymentTransaction.customer_id == customer_id)
    if payment_id is not None:
        query = query.where(PaymentTransaction.payment_id == payment_id)
    if external_id:
        query = query.where(PaymentTransaction.external_id.ilike(f"%{external_id.strip()}%"))

    count_query = select(func.count(PaymentTransaction.id))
    if normalized_status:
        count_query = count_query.where(PaymentTransaction.status == normalized_status)
    if customer_id is not None:
        count_query = count_query.where(PaymentTransaction.customer_id == customer_id)
    if payment_id is not None:
        count_query = count_query.where(PaymentTransaction.payment_id == payment_id)
    if external_id:
        count_query = count_query.where(PaymentTransaction.external_id.ilike(f"%{external_id.strip()}%"))

    total = int((await db.execute(count_query)).scalar_one())
    result = await db.execute(
        query.order_by(PaymentTransaction.created_at.desc(), PaymentTransaction.id.desc())
        .offset((page - 1) * page_size)
        .limit(page_size)
    )
    transactions = result.scalars().all()

    def serialize(transaction: PaymentTransaction) -> Dict[str, Any]:
        return {
            "id": transaction.id,
            "external_id": transaction.external_id,
            "provider": transaction.provider,
            "provider_payment_id": transaction.provider_payment_id,
            "user_id": transaction.user_id,
            "customer_id": transaction.customer_id,
            "payment_id": transaction.payment_id,
            "payment_method": transaction.payment_method,
            "amount": str(transaction.amount),
            "currency": transaction.currency,
            "status": transaction.status,
            "provider_response": transaction.provider_response,
            "failure_reason": transaction.failure_reason,
            "created_at": transaction.created_at.isoformat() if transaction.created_at else None,
            "updated_at": transaction.updated_at.isoformat() if transaction.updated_at else None,
            "confirmed_at": transaction.confirmed_at.isoformat() if transaction.confirmed_at else None,
        }

    return {
        "count": total,
        "page": page,
        "page_size": page_size,
        "total_pages": (total + page_size - 1) // page_size,
        "results": [serialize(transaction) for transaction in transactions],
    }
