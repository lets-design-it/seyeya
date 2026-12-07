import React from 'react';
import { ReportsView } from './ReportsView';

export const Overview: React.FC = () => {
  return <ReportsView activeSubTab="executive" hideSubTabs hideDateFilter />;
};

export default Overview;
