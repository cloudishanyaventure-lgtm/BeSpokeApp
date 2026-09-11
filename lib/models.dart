/// Typed views of the backend DTOs (backend/src/main/java/com/BeSpoke/dto).
/// Field names mirror the JSON exactly, except `DrawingCounts.finalCount`
/// (JSON `final`, a Dart keyword).
library;

// ---- admin-managed picklists -----------------------------------------------

/// One /api/public/options entry — same shape the web reads (lib/options.ts).
class OptionItem {
  final String value;
  final String label;
  final String? note;

  OptionItem.fromJson(Map<String, dynamic> j)
    : value = (j['value'] ?? '') as String,
      label = (j['label'] ?? '') as String,
      note = j['note'] as String?;
}

/// Every dropdown/chip list, keyed by platform_options list key. Filled by
/// [Api.refreshOptions] on app start; empty until then (or offline), so every
/// reader falls back to the compiled-in defaults below.
Map<String, List<OptionItem>> platformOptions = const {};

List<OptionItem>? _options(String key) {
  final list = platformOptions[key];
  return list == null || list.isEmpty ? null : list;
}

/// Labels for [key], or [fallback] when the fetch failed or the key is
/// missing — a dropdown must never be blank offline.
List<String> optionLabels(String key, List<String> fallback) =>
    _options(key)?.map((o) => o.label).toList() ?? fallback;

/// Signup domain lists — served from /api/public/options, seeded like the web.
const _fallbackCities = [
  'Delhi',
  'Gurugram',
  'Noida',
  'Ghaziabad',
  'Faridabad',
  'Mumbai',
  'Pune',
  'Bengaluru',
  'Hyderabad',
  'Chennai',
  'Kolkata',
  'Jaipur',
  'Chandigarh',
  'Other',
];

List<String> get cities => optionLabels('CITY', _fallbackCities);

/// API value → label, in display order.
const _fallbackPropertyTypes = {
  'APARTMENT': 'Apartment',
  'BUILDER_FLOOR': 'Builder floor',
  'VILLA': 'Villa',
  'INDEPENDENT_HOUSE': 'Independent house',
  'COMMERCIAL': 'Commercial space',
};

Map<String, String> get propertyTypes {
  final options = _options('PROPERTY_TYPE');
  if (options == null) return _fallbackPropertyTypes;
  return {for (final o in options) o.value: o.label};
}

DateTime? _dt(dynamic v) =>
    v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;

double _num(dynamic v) => v is num ? v.toDouble() : 0;

int _int(dynamic v) => v is num ? v.toInt() : 0;

List<T> _list<T>(dynamic v, T Function(Map<String, dynamic>) parse) => v is List
    ? v.whereType<Map<String, dynamic>>().map(parse).toList()
    : const [];

/// UserDto — also the shape returned inside the login response.
class User {
  final int id;
  final String name;
  final String email;
  final String? phone;
  final String role;
  final String? city;
  final String? title;
  final String? companyName;

  User.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      name = (j['name'] ?? '') as String,
      email = (j['email'] ?? '') as String,
      phone = j['phone'] as String?,
      role = (j['role'] ?? '') as String,
      city = j['city'] as String?,
      title = j['title'] as String?,
      companyName = j['companyName'] as String?;

  String get firstName => name.trim().split(' ').first;
}

class AppNotification {
  final int id;
  final String title;
  final String body;
  final String link;
  final DateTime? createdAt;
  final DateTime? readAt;

  AppNotification.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      title = (j['title'] ?? '') as String,
      body = (j['body'] ?? '') as String,
      link = (j['link'] ?? '') as String,
      createdAt = _dt(j['createdAt']),
      readAt = _dt(j['readAt']);

  bool get isRead => readAt != null;
}

// ---- journey --------------------------------------------------------------

class Journey {
  final LeadJourney? lead;
  final DesignerCard? designer;
  final ProjectSummary? project;
  final bool hasForm;
  final String? formStatus;
  final int quoteCount;
  final int pendingQuoteCount;
  final int invoiceCount;
  final int unreadMessages;
  final CompanyCard? company;

  /// POOL | TRANSFERRED | ACCEPTED — messaging unlocks only at ACCEPTED.
  final String? transferState;
  final List<RouteEvent> routeHistory;
  final DrawingCounts drawingCounts;

  Journey.fromJson(Map<String, dynamic> j)
    : lead = j['lead'] is Map
          ? LeadJourney.fromJson(j['lead'] as Map<String, dynamic>)
          : null,
      designer = j['designer'] is Map
          ? DesignerCard.fromJson(j['designer'] as Map<String, dynamic>)
          : null,
      project = j['project'] is Map
          ? ProjectSummary.fromJson(j['project'] as Map<String, dynamic>)
          : null,
      hasForm = j['hasForm'] == true,
      formStatus = j['formStatus'] as String?,
      quoteCount = _int(j['quoteCount']),
      pendingQuoteCount = _int(j['pendingQuoteCount']),
      invoiceCount = _int(j['invoiceCount']),
      unreadMessages = _int(j['unreadMessages']),
      company = j['company'] is Map
          ? CompanyCard.fromJson(j['company'] as Map<String, dynamic>)
          : null,
      transferState = j['transferState'] as String?,
      routeHistory = _list(j['routeHistory'], RouteEvent.fromJson),
      drawingCounts = DrawingCounts.fromJson(
        j['drawingCounts'] is Map
            ? j['drawingCounts'] as Map<String, dynamic>
            : const {},
      );

  bool get messagingUnlocked => transferState == 'ACCEPTED';
}

class LeadJourney {
  final int id;
  final String status;
  final DateTime? createdAt;
  final List<StageEvent> stageHistory;

  LeadJourney.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      status = (j['status'] ?? '') as String,
      createdAt = _dt(j['createdAt']),
      stageHistory = _list(j['stageHistory'], StageEvent.fromJson);
}

class StageEvent {
  final String stage;
  final DateTime? at;
  StageEvent.fromJson(Map<String, dynamic> j)
    : stage = (j['stage'] ?? '') as String,
      at = _dt(j['at']);
}

class RouteEvent {
  final String state;
  final DateTime? at;
  final String? companyName;
  RouteEvent.fromJson(Map<String, dynamic> j)
    : state = (j['state'] ?? '') as String,
      at = _dt(j['at']),
      companyName = j['companyName'] as String?;
}

class DesignerCard {
  final String name;
  final String? title;
  final String? phone;
  DesignerCard.fromJson(Map<String, dynamic> j)
    : name = (j['name'] ?? '') as String,
      title = j['title'] as String?,
      phone = j['phone'] as String?;
}

class CompanyCard {
  final String name;
  final String? logoUrl;
  final String? city;
  CompanyCard.fromJson(Map<String, dynamic> j)
    : name = (j['name'] ?? '') as String,
      logoUrl = j['logoUrl'] as String?,
      city = j['city'] as String?;
}

class DrawingCounts {
  final int wip;
  final int pending;
  final int approved;
  final int finalCount; // JSON key is "final"
  DrawingCounts.fromJson(Map<String, dynamic> j)
    : wip = _int(j['wip']),
      pending = _int(j['pending']),
      approved = _int(j['approved']),
      finalCount = _int(j['final']);
}

class ProjectSummary {
  final int id;
  final String name;
  final String? stage;
  final String? health;
  final String? designerName;
  final DateTime? startDate;
  final DateTime? targetDate;
  final int completionPct;

  ProjectSummary.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      name = (j['name'] ?? '') as String,
      stage = j['stage'] as String?,
      health = j['health'] as String?,
      designerName = j['designerName'] as String?,
      startDate = _dt(j['startDate']),
      targetDate = _dt(j['targetDate']),
      completionPct = _int(j['completionPct']);
}

// ---- drawings -------------------------------------------------------------

class Drawing {
  final int id;
  final int revisionNumber;
  final int? previousRevisionId;
  final DateTime? supersededAt;
  final String title;
  final String? floorLabel;
  final String? spaceLabel;
  final String? fileUrl;
  final String? notes;

  /// WIP → PENDING_APPROVAL (studio review) → APPROVED (awaiting the
  /// customer) → FINAL (customer approved, frozen).
  final String status;
  final String? uploadedByName;
  final DateTime? submittedAt;
  final String? approvedByName;
  final DateTime? approvedAt;
  final DateTime? customerApprovedAt;
  final String? rejectionReason;
  final String? pendingWith;
  final DateTime? createdAt;

  Drawing.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      revisionNumber = j['revisionNumber'] == null ? 1 : _int(j['revisionNumber']),
      previousRevisionId = j['previousRevisionId'] == null ? null : _int(j['previousRevisionId']),
      supersededAt = _dt(j['supersededAt']),
      title = (j['title'] ?? '') as String,
      floorLabel = j['floorLabel'] as String?,
      spaceLabel = j['spaceLabel'] as String?,
      fileUrl = j['fileUrl'] as String?,
      notes = j['notes'] as String?,
      status = (j['status'] ?? '') as String,
      uploadedByName = j['uploadedByName'] as String?,
      submittedAt = _dt(j['submittedAt']),
      approvedByName = j['approvedByName'] as String?,
      approvedAt = _dt(j['approvedAt']),
      customerApprovedAt = _dt(j['customerApprovedAt']),
      rejectionReason = j['rejectionReason'] as String?,
      pendingWith = j['pendingWith'] as String?,
      createdAt = _dt(j['createdAt']);

  /// Best date to show on a card: shared date, else created.
  DateTime? get sharedAt => submittedAt ?? createdAt;
}

// ---- project documents ------------------------------------------------------

/// DocumentDto — contracts, site photos, invoices, warranties, handover records.
class ProjectDocument {
  final int id;
  final String name;
  final String type;
  final String contentType;

  /// SHARED (awaiting the customer where applicable) | ACCEPTED |
  /// CHANGES_REQUESTED. DRAFT is filtered out server-side for customers.
  final String status;
  final int revisionNumber;
  final DateTime? supersededAt;
  final String? uploadedByName;
  final DateTime? createdAt;
  final String? decidedByName;
  final DateTime? decidedAt;
  final String? feedback;
  final String? fileUrl;

  ProjectDocument.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      name = (j['name'] ?? '') as String,
      type = (j['type'] ?? '') as String,
      contentType = (j['contentType'] ?? '') as String,
      status = (j['status'] ?? '') as String,
      revisionNumber = j['revisionNumber'] == null ? 1 : _int(j['revisionNumber']),
      supersededAt = _dt(j['supersededAt']),
      uploadedByName = j['uploadedByName'] as String?,
      createdAt = _dt(j['createdAt']),
      decidedByName = j['decidedByName'] as String?,
      decidedAt = _dt(j['decidedAt']),
      feedback = j['feedback'] as String?,
      fileUrl = j['fileUrl'] as String?;

  bool get isImage => contentType.startsWith('image/');

  /// Only contracts and handover records take a customer decision, and only
  /// while this is the latest shared version.
  bool get needsDecision =>
      status == 'SHARED' &&
      supersededAt == null &&
      (type == 'CONTRACT' || type == 'HANDOVER');
}

// ---- quotes ---------------------------------------------------------------

class Quote {
  final int id;
  final int version;
  final String title;

  /// DRAFT | SENT | APPROVED | CHANGES_REQUESTED
  final String status;
  final DateTime? validUntil;
  final DateTime? sentAt;
  final DateTime? decidedAt;
  final String? customerComment;
  final DateTime? createdAt;
  final double subtotal;
  final double gst;
  final double total;
  final List<QuoteItem> items;

  Quote.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      version = _int(j['version']),
      title = (j['title'] ?? '') as String,
      status = (j['status'] ?? '') as String,
      validUntil = _dt(j['validUntil']),
      sentAt = _dt(j['sentAt']),
      decidedAt = _dt(j['decidedAt']),
      customerComment = j['customerComment'] as String?,
      createdAt = _dt(j['createdAt']),
      subtotal = _num(j['subtotal']),
      gst = _num(j['gst']),
      total = _num(j['total']),
      items = _list(j['items'], QuoteItem.fromJson);
}

class QuoteItem {
  final int id;
  final String category;
  final String description;
  final double qty;
  final double rate;
  final int gstPct;
  final double lineTotal;

  QuoteItem.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      category = (j['category'] ?? '') as String,
      description = (j['description'] ?? '') as String,
      qty = _num(j['qty']),
      rate = _num(j['rate']),
      gstPct = _int(j['gstPct']),
      lineTotal = _num(j['lineTotal']);
}

// ---- invoices -------------------------------------------------------------

class Invoice {
  final int id;
  final String? number;
  final String title;
  final String? projectName;
  final String? milestoneTitle;
  final double amount;
  final int gstPct;
  final double total;
  final double paid;
  final double balance;
  final DateTime? dueDate;

  /// SENT | PARTIALLY_PAID | PAID | OVERDUE (DRAFT is filtered out server-side)
  final String status;
  final DateTime? createdAt;
  final List<Payment> payments;

  Invoice.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      number = j['number'] as String?,
      title = (j['title'] ?? '') as String,
      projectName = j['projectName'] as String?,
      milestoneTitle = j['milestoneTitle'] as String?,
      amount = _num(j['amount']),
      gstPct = _int(j['gstPct']),
      total = _num(j['total']),
      paid = _num(j['paid']),
      balance = _num(j['balance']),
      dueDate = _dt(j['dueDate']),
      status = (j['status'] ?? '') as String,
      createdAt = _dt(j['createdAt']),
      payments = _list(j['payments'], Payment.fromJson);

  bool get overdue => status == 'OVERDUE';
  double get progress => total <= 0 ? 0 : (paid / total).clamp(0, 1).toDouble();
}

class Payment {
  final int id;
  final double amount;
  final String mode;
  final String? reference;
  final DateTime? paidAt;
  final String? recordedByName;

  Payment.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      amount = _num(j['amount']),
      mode = (j['mode'] ?? '') as String,
      reference = j['reference'] as String?,
      paidAt = _dt(j['paidAt']),
      recordedByName = j['recordedByName'] as String?;
}

// ---- messages -------------------------------------------------------------

class Message {
  final int id;
  final int senderId;
  final String senderName;
  final String senderRole;
  final String body;
  final DateTime? createdAt;
  final DateTime? readAt;

  Message.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      senderId = _int(j['senderId']),
      senderName = (j['senderName'] ?? '') as String,
      senderRole = (j['senderRole'] ?? '') as String,
      body = (j['body'] ?? '') as String,
      createdAt = _dt(j['createdAt']),
      readAt = _dt(j['readAt']);

  bool get fromCustomer => senderRole == 'CUSTOMER';
}

// ---- requirement form -----------------------------------------------------

/// Only the fields the brief screen renders are typed; [raw] carries the rest
/// of RequirementFormDto (40+ fields) for anything else.
class RequirementForm {
  final Map<String, dynamic> raw;
  final int id;
  final String status; // DRAFT | SUBMITTED | APPROVED | LOCKED
  final DateTime? submittedAt;
  final DateTime? studioApprovedAt;
  final DateTime? updatedAt;
  final String? spaceType;
  final String? projectType;
  final String? projectSegment;
  final String? scopeOfWork;
  final int? totalAreaSqft;
  final String? occupancyStatus;
  final int? wfhMembers;
  final String? guestFrequency;
  final String? petsKids;
  final String? accessibilityNeeds;
  final String? preferredStyle;
  final String? secondaryStyle;
  final String? colourPalette;
  final String? woodTone;
  final String? metalFinish;
  final String? flooringPreference;
  final String? budgetRange;
  final String? budgetFlexibility;
  final String? priorityAreas;
  final DateTime? targetMoveInDate;
  final List<Room> rooms;

  RequirementForm.fromJson(Map<String, dynamic> j)
    : raw = j,
      id = _int(j['id']),
      status = (j['status'] ?? 'DRAFT') as String,
      submittedAt = _dt(j['submittedAt']),
      studioApprovedAt = _dt(j['studioApprovedAt']),
      updatedAt = _dt(j['updatedAt']),
      spaceType = j['spaceType'] as String?,
      projectType = j['projectType'] as String?,
      projectSegment = j['projectSegment'] as String?,
      scopeOfWork = j['scopeOfWork'] as String?,
      totalAreaSqft = j['totalAreaSqft'] is num
          ? _int(j['totalAreaSqft'])
          : null,
      occupancyStatus = j['occupancyStatus'] as String?,
      wfhMembers = j['wfhMembers'] is num ? _int(j['wfhMembers']) : null,
      guestFrequency = j['guestFrequency'] as String?,
      petsKids = j['petsKids'] as String?,
      accessibilityNeeds = j['accessibilityNeeds'] as String?,
      preferredStyle = j['preferredStyle'] as String?,
      secondaryStyle = j['secondaryStyle'] as String?,
      colourPalette = j['colourPalette'] as String?,
      woodTone = j['woodTone'] as String?,
      metalFinish = j['metalFinish'] as String?,
      flooringPreference = j['flooringPreference'] as String?,
      budgetRange = j['budgetRange'] as String?,
      budgetFlexibility = j['budgetFlexibility'] as String?,
      priorityAreas = j['priorityAreas'] as String?,
      targetMoveInDate = _dt(j['targetMoveInDate']),
      rooms = _list(j['rooms'], Room.fromJson);

  bool get submitted => status != 'DRAFT'; // SUBMITTED, APPROVED or LOCKED
  bool get approved => status == 'APPROVED';
  bool get locked => status == 'LOCKED';
}

/// An entry in the brief's history — mirrors the backend's ActivityDto.
class BriefActivity {
  final int id;
  final String type;
  final String body;
  final String? authorName;
  final DateTime? createdAt;

  BriefActivity.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      type = (j['type'] ?? 'SYSTEM') as String,
      body = (j['body'] ?? '') as String,
      authorName = j['authorName'] as String?,
      createdAt = _dt(j['createdAt']);
}

class Room {
  final int id;
  final String? roomType;
  final String? label;
  final String? floor;
  final String? primaryUse;
  final String? mustHaves;
  final String? storageNeeds;
  final String? colorPreference;
  final String? notes;
  final List<RoomItem> items;

  Room.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      roomType = j['roomType'] as String?,
      label = j['label'] as String?,
      floor = j['floor'] as String?,
      primaryUse = j['primaryUse'] as String?,
      mustHaves = j['mustHaves'] as String?,
      storageNeeds = j['storageNeeds'] as String?,
      colorPreference = j['colorPreference'] as String?,
      notes = j['notes'] as String?,
      items = _list(j['items'], RoomItem.fromJson);

  String get displayName =>
      (label?.isNotEmpty ?? false) ? label! : (roomType ?? 'Room');
}

class RoomItem {
  final String? category;
  final String? item;
  final String? note;
  RoomItem.fromJson(Map<String, dynamic> j)
    : category = j['category'] as String?,
      item = j['item'] as String?,
      note = j['note'] as String?;
}

// ---- shop -----------------------------------------------------------------

class Product {
  final Map<String, dynamic>? spatial;
  final int id;
  final String name;
  final String? description;

  /// DESIGNS | FURNITURE | MATERIALS
  final String category;
  final String? roomType;
  final double price;
  final String? imageUrl;
  final Vendor? vendor;

  Product.fromJson(Map<String, dynamic> j)
    : spatial = j['spatial'] is Map ? Map<String, dynamic>.from(j['spatial']) : null,
      id = _int(j['id']),
      name = (j['name'] ?? '') as String,
      description = j['description'] as String?,
      category = (j['category'] ?? '') as String,
      roomType = j['roomType'] as String?,
      price = _num(j['price']),
      imageUrl = j['imageUrl'] as String?,
      vendor = j['vendor'] is Map
          ? Vendor.fromJson(j['vendor'] as Map<String, dynamic>)
          : null;
}

class Vendor {
  final int id;
  final String name;
  final String? city;
  Vendor.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      name = (j['name'] ?? '') as String,
      city = j['city'] as String?;
}
