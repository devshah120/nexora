import 'package:flutter/material.dart';

import 'forms/form_config.dart';
import '../core/theme/app_icons.dart';

/// The mobile app's module map, mirroring the backend registries:
/// `src/lib/documents/registry.ts` (DOCUMENTS), `src/lib/resources/*Registry.ts`
/// (masters), `src/lib/payments/types.ts` (PAYMENT_TYPES) and the permission
/// keys in `permissionCatalog.ts`. Keys here are the backend's own slugs, so
/// `/api/documents/<key>` and `/api/masters/<key>` work with no translation.

enum PartyKind { customer, vendor }

class DocType {
  const DocType(this.key, this.label, this.title, this.party, this.icon, {this.requiresWarehouse = false});
  final String key;
  final String label;
  final String title;
  final PartyKind party;
  final IconData icon;
  final bool requiresWarehouse;

  String get viewPermission => '$key.view';
  String get createPermission => '$key.create';
  String get editPermission => '$key.edit';
  bool get isSales => party == PartyKind.customer;
  String get partyLabel => isSales ? 'Customer' : 'Vendor';
  String get partyField => isSales ? 'customer' : 'vendor';
  String get partyIdField => isSales ? 'customerId' : 'vendorId';
  String get partyResource => isSales ? 'customers' : 'vendors';
}

abstract final class DocTypes {
  static const salesQuotations = DocType('sales-quotations', 'Sales Quotation', 'Sales Quotations', PartyKind.customer, AppIcons.quote);
  static const salesOrders = DocType('sales-orders', 'Sales Order', 'Sales Orders', PartyKind.customer, AppIcons.bag);
  static const deliveryChallans = DocType('delivery-challans', 'Delivery Challan', 'Delivery Challans', PartyKind.customer, AppIcons.truck, requiresWarehouse: true);
  static const salesInvoices = DocType('sales-invoices', 'Sales Invoice', 'Sales Invoices', PartyKind.customer, AppIcons.invoice);
  static const salesReturns = DocType('sales-returns', 'Sales Return', 'Sales Returns', PartyKind.customer, AppIcons.returns, requiresWarehouse: true);
  static const creditNotes = DocType('credit-notes', 'Credit Note', 'Credit Notes', PartyKind.customer, AppIcons.noteEdit);
  static const purchaseOrders = DocType('purchase-orders', 'Purchase Order', 'Purchase Orders', PartyKind.vendor, AppIcons.cart);
  static const goodsReceipts = DocType('goods-receipts', 'Goods Receipt', 'Goods Receipts', PartyKind.vendor, AppIcons.stockAudit, requiresWarehouse: true);
  static const purchaseInvoices = DocType('purchase-invoices', 'Purchase Invoice', 'Purchase Invoices', PartyKind.vendor, AppIcons.document);
  static const purchaseReturns = DocType('purchase-returns', 'Purchase Return', 'Purchase Returns', PartyKind.vendor, AppIcons.enter, requiresWarehouse: true);
  static const debitNotes = DocType('debit-notes', 'Debit Note', 'Debit Notes', PartyKind.vendor, AppIcons.note);

  static const sales = [salesQuotations, salesOrders, deliveryChallans, salesInvoices, salesReturns, creditNotes];
  static const purchase = [purchaseOrders, goodsReceipts, purchaseInvoices, purchaseReturns, debitNotes];
  static const all = [...sales, ...purchase];

  static DocType? byKey(String key) {
    for (final d in all) {
      if (d.key == key) return d;
    }
    return null;
  }

  /// Statuses each workflow uses (src/lib/documents/workflows.ts), for list filters.
  static const statuses = <String, List<String>>{
    'sales-quotations': ['DRAFT', 'SENT', 'UNDER_NEGOTIATION', 'APPROVED', 'REJECTED', 'EXPIRED', 'CONVERTED', 'CANCELLED'],
    'sales-orders': ['DRAFT', 'PENDING_APPROVAL', 'CONFIRMED', 'PARTIALLY_DELIVERED', 'DELIVERED', 'PARTIALLY_INVOICED', 'INVOICED', 'COMPLETED', 'CANCELLED'],
    'delivery-challans': ['DRAFT', 'CONFIRMED', 'DISPATCHED', 'DELIVERED', 'CANCELLED'],
    'sales-invoices': ['DRAFT', 'POSTED', 'PARTIALLY_PAID', 'PAID', 'CANCELLED'],
    'sales-returns': ['DRAFT', 'APPROVED', 'RECEIVED', 'COMPLETED', 'CANCELLED'],
    'credit-notes': ['DRAFT', 'ISSUED', 'CANCELLED'],
    'purchase-orders': ['DRAFT', 'PENDING_APPROVAL', 'CONFIRMED', 'PARTIALLY_RECEIVED', 'RECEIVED', 'PARTIALLY_INVOICED', 'INVOICED', 'COMPLETED', 'CANCELLED'],
    'goods-receipts': ['DRAFT', 'CONFIRMED', 'RECEIVED', 'CANCELLED'],
    'purchase-invoices': ['DRAFT', 'POSTED', 'PARTIALLY_PAID', 'PAID', 'CANCELLED'],
    'purchase-returns': ['DRAFT', 'APPROVED', 'DISPATCHED', 'COMPLETED', 'CANCELLED'],
    'debit-notes': ['DRAFT', 'ISSUED', 'CANCELLED'],
  };
}

/// How a master's records are titled in lists. Anything not listed falls
/// back to a heuristic (name/title + the first *Code field).
class MasterType {
  const MasterType(this.key, this.label, this.title, this.icon, {this.codeField, this.titleField = 'name', this.subtitleFields = const [], this.moneyField, this.moneyLabel, this.titleRef});
  final String key;
  final String label;
  final String title;
  final IconData icon;
  final String? codeField;
  final String titleField;
  final List<String> subtitleFields;
  final String? moneyField;
  final String? moneyLabel;

  /// Records without a name of their own are titled by what they point at
  /// (an appraisal by its employee): the reference column to show.
  final String? titleRef;

  String get viewPermission => '$key.view';

  /// The website's form for this master; its fields and rights.
  ResourceForm? get form => FormCatalog.current.resources[key];
  String get createPermission => form?.createPermission ?? '$key.create';
  String get editPermission => form?.editPermission ?? '$key.edit';
  String get deletePermission => form?.deletePermission ?? '$key.delete';
}

abstract final class Masters {
  static const customers = MasterType('customers', 'Customer', 'Customers', AppIcons.users, codeField: 'customerCode', subtitleFields: ['companyName', 'phone', 'billingAddress.city']);
  static const vendors = MasterType('vendors', 'Vendor', 'Vendors', AppIcons.store, codeField: 'vendorCode', subtitleFields: ['companyName', 'phone', 'city']);
  static const agents = MasterType('agents', 'Agent', 'Sales Agents', AppIcons.support, codeField: 'agentCode', subtitleFields: ['phone', 'email']);
  static const transporters = MasterType('transporters', 'Transporter', 'Transporters', AppIcons.truck, codeField: 'transporterCode', subtitleFields: ['phone', 'transporterId']);
  static const items = MasterType('items', 'Product', 'Products', AppIcons.apparel, codeField: 'itemCode', subtitleFields: ['style', 'hsnCode'], moneyField: 'sellingPrice', moneyLabel: 'MRP');
  static const categories = MasterType('categories', 'Category', 'Categories', AppIcons.category, codeField: 'categoryCode');
  static const brands = MasterType('brands', 'Brand', 'Brands', AppIcons.tag, codeField: 'brandCode');
  static const units = MasterType('units', 'Unit', 'Units', AppIcons.ruler, codeField: 'unitCode');
  static const warehouses = MasterType('warehouses', 'Warehouse', 'Warehouses', AppIcons.warehouse, codeField: 'code', subtitleFields: ['address']);
  static const branches = MasterType('branches', 'Branch', 'Branches', AppIcons.building, codeField: 'code', subtitleFields: ['city']);
  static const departments = MasterType('departments', 'Store Section', 'Store Sections', AppIcons.layout, codeField: 'departmentCode', subtitleFields: ['headName']);
  static const taxRates = MasterType('tax-rates', 'Tax Rate', 'Tax Rates', AppIcons.percent, subtitleFields: ['hsnCodes']);
  static const paymentTerms = MasterType('payment-terms', 'Payment Term', 'Payment Terms', AppIcons.eventNote, subtitleFields: ['description']);
  static const bankAccounts = MasterType('bank-accounts', 'Bank Account', 'Bank Accounts', AppIcons.bank, titleField: 'accountName', subtitleFields: ['bankName', 'accountNumber']);
  static const chartOfAccounts = MasterType('chart-of-accounts', 'Account', 'Chart of Accounts', AppIcons.tree, codeField: 'code', subtitleFields: ['type']);

  static const categoryVariants = MasterType('category-variants', 'Size & Colour Set', 'Size & Colour Sets', AppIcons.grid, titleRef: 'categoryId', subtitleFields: ['sizes', 'colours']);
  static const comboProducts = MasterType('combo-products', 'Product Bundle', 'Product Bundles', AppIcons.package, codeField: 'comboCode', moneyField: 'sellingPrice');
  static const salesTerms = MasterType('sales-terms', 'Selling Terms', 'Selling Terms', AppIcons.terms, titleField: 'title', subtitleFields: ['body']);
  static const purchaseTerms = MasterType('purchase-terms', 'Buying Terms', 'Buying Terms', AppIcons.terms, titleField: 'title', subtitleFields: ['body']);
  static const coupons = MasterType('coupons', 'Promo Code', 'Promo Codes', AppIcons.ticket, titleField: 'couponCode', subtitleFields: ['description']);
  static const memberships = MasterType('memberships', 'Member Plan', 'Member Plans', AppIcons.membership, codeField: 'membershipNumber', titleField: 'planName', subtitleFields: ['endDate']);
  static const discounts = MasterType('discounts', 'Price Offer', 'Price Offers', AppIcons.offer);
  static const loyaltyPrograms = MasterType('loyalty-programs', 'Reward Program', 'Reward Points', AppIcons.loyalty);
  static const feedback = MasterType('feedback', 'Feedback', 'Customer Voice', AppIcons.reviews, codeField: 'feedbackCode', titleField: 'customerName', subtitleFields: ['comments']);
  static const additionalCharges = MasterType('additional-charges', 'Extra Charge', 'Extra Charges', AppIcons.addCard);

  // HRMS masters.
  static const hrDepartments = MasterType('hr-departments', 'Department', 'Departments', AppIcons.corporate, codeField: 'code');
  static const hrDesignations = MasterType('hr-designations', 'Designation', 'Designations', AppIcons.employee, codeField: 'code');
  static const hrGrades = MasterType('hr-grades', 'Grade', 'Grades', AppIcons.barChart, codeField: 'code');
  static const hrShifts = MasterType('hr-shifts', 'Shift', 'Shifts', AppIcons.clock, codeField: 'code', subtitleFields: ['startTime', 'endTime']);
  static const hrHolidays = MasterType('hr-holidays', 'Holiday', 'Holidays', AppIcons.holiday, subtitleFields: ['date', 'holidayType']);
  static const hrEmployees = MasterType('hr-employees', 'Employee', 'Employee Records', AppIcons.employee, codeField: 'employeeCode', subtitleFields: ['workEmail', 'phone']);
  static const hrSalaryStructures = MasterType('hr-salary-structures', 'Salary Structure', 'Salary Structures', AppIcons.wallet, codeField: 'code');
  static const hrAssets = MasterType('hr-assets', 'Asset', 'Employee Assets', AppIcons.devices, codeField: 'assetTag', subtitleFields: ['category', 'serialNumber']);
  static const hrAppraisals = MasterType('hr-appraisals', 'Appraisal', 'Appraisals', AppIcons.insights, codeField: 'code', titleField: 'period', titleRef: 'employeeId', subtitleFields: ['period']);
  static const hrJobOpenings = MasterType('hr-job-openings', 'Job Opening', 'Job Openings', AppIcons.work, titleField: 'title', subtitleFields: ['location']);
  static const hrCandidates = MasterType('hr-candidates', 'Candidate', 'Candidates', AppIcons.personSearch, subtitleFields: ['email', 'phone']);
  static const hrContractors = MasterType('hr-contractors', 'Contractor', 'Contractors', AppIcons.labour, codeField: 'contractorCode', subtitleFields: ['phone']);
  static const hrContractWorkers = MasterType('hr-contract-workers', 'Contract Worker', 'Contract Workers', AppIcons.construction, codeField: 'workerCode', subtitleFields: ['phone']);
  static const hrLeaveTypes = MasterType('hr-leave-types', 'Leave Type', 'Leave Types', AppIcons.leave, codeField: 'code');
  static const hrAnnouncements = MasterType('hr-announcements', 'Announcement', 'Announcements', AppIcons.campaign, titleField: 'title', subtitleFields: ['publishDate']);
  static const hrLeaveGroups = MasterType('hr-leave-groups', 'Leave Group', 'Leave Groups', AppIcons.groups, codeField: 'code', subtitleFields: ['description']);
  static const hrGradeLeaveGroups = MasterType('hr-grade-leave-groups', 'Leave Group of a Grade', 'Leave Group by Grade', AppIcons.link, titleRef: 'gradeId');
  static const hrHolidayCalendars = MasterType('hr-holiday-calendars', 'Holiday Calendar', 'Holiday Calendars', AppIcons.event, codeField: 'code', subtitleFields: ['description']);
  static const hrAttendanceReasons = MasterType('hr-attendance-reasons', 'Attendance Reason', 'Attendance Reasons', AppIcons.calendarEdit);
  static const hrPayComponents = MasterType('hr-pay-components', 'Pay Component', 'Pay Components', AppIcons.extension, codeField: 'code');
  static const hrPtSlabs = MasterType('hr-pt-slabs', 'PT Slab', 'PT Slabs', AppIcons.grades, titleField: 'state', moneyField: 'amount');
  static const hrIncentiveMatrices = MasterType('hr-incentive-matrices', 'Incentive Matrix', 'Incentive Matrix', AppIcons.trophy, codeField: 'code');
  static const hrLabourIncentiveMatrices = MasterType('hr-labour-incentive-matrices', 'Labour Incentive Matrix', 'Labour Incentive Matrix', AppIcons.trophy, codeField: 'code');

  static const all = [
    customers, vendors, agents, transporters, items, categories, brands, units, warehouses, branches, departments, taxRates, paymentTerms, bankAccounts, chartOfAccounts,
    categoryVariants, comboProducts, salesTerms, purchaseTerms, coupons, memberships, discounts, loyaltyPrograms, feedback, additionalCharges,
    hrDepartments, hrDesignations, hrGrades, hrShifts, hrHolidays, hrEmployees, hrSalaryStructures, hrAssets, hrAppraisals, hrJobOpenings, hrCandidates, hrContractors, hrContractWorkers, hrLeaveTypes, hrAnnouncements,
    hrLeaveGroups, hrGradeLeaveGroups, hrHolidayCalendars, hrAttendanceReasons, hrPayComponents, hrPtSlabs, hrIncentiveMatrices, hrLabourIncentiveMatrices,
  ];

  static MasterType? byKey(String key) {
    for (final m in all) {
      if (m.key == key) return m;
    }
    return null;
  }
}

class PaymentType {
  const PaymentType(this.key, this.label, this.title, this.party, this.icon);
  final String key;
  final String label;
  final String title;
  final PartyKind party;
  final IconData icon;

  String get viewPermission => '$key.view';
  String get createPermission => '$key.create';
  String get cancelPermission => '$key.cancel';
  String get partyLabel => party == PartyKind.customer ? 'Customer' : 'Vendor';
  String get partyResource => party == PartyKind.customer ? 'customers' : 'vendors';
}

abstract final class PaymentTypes {
  static const receipts = PaymentType('receipts', 'Receipt', 'Receipts', PartyKind.customer, AppIcons.moneyIn);
  static const payments = PaymentType('payments', 'Payment', 'Payments', PartyKind.vendor, AppIcons.moneyOut);
  static const all = [receipts, payments];
  static PaymentType? byKey(String key) => key == 'receipts' ? receipts : key == 'payments' ? payments : null;
}

/// Payment modes accepted by `paymentCreateSchema` (PAYMENT_MODES).
const paymentModes = ['CASH', 'BANK', 'UPI', 'CHEQUE', 'CARD', 'ADJUSTMENT'];

/// Expense claim categories (CLAIM_CATEGORIES in src/models/hr.ts).
const claimCategories = ['TRAVEL', 'FOOD', 'ACCOMMODATION', 'FUEL', 'PHONE_INTERNET', 'MEDICAL', 'OFFICE_SUPPLIES', 'OTHER'];
