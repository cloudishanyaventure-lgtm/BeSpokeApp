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

  /// Offline fallback entry: value doubles as label.
  const OptionItem.of(this.value) : label = value, note = null;
  const OptionItem.labelled(this.value, this.label) : note = null;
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

/// Server project names embed the raw property enum ("Riya · APARTMENT");
/// swap those tokens for their labels.
String projectLabel(String name) => name.replaceAllMapped(
  RegExp(r'\b[A-Z][A-Z_]+\b'),
  (m) => propertyTypes[m[0]] ?? m[0]!,
);

/// Trimmed non-empty string, else null (absent, null or blank keys).
String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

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
  final String? avatarUrl;
  final String? bespokeClientId;

  /// ISO-2 market of the account ("IN", "GB"); absent on older servers.
  final String? country;

  User.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      country = j['country'] as String?,
      name = projectLabel((j['name'] ?? '') as String),
      email = (j['email'] ?? '') as String,
      phone = j['phone'] as String?,
      role = (j['role'] ?? '') as String,
      city = j['city'] as String?,
      title = j['title'] as String?,
      companyName = j['companyName'] as String?,
      avatarUrl = j['avatarUrl'] as String?,
      bespokeClientId = j['bespokeClientId']?.toString();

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
  final DesignerCard? siteManager;
  final StudioReview? myReview;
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

  /// Last moment the customer may cancel with this studio; null where the
  /// market has no cancellation window (India) or no studio is chosen.
  final DateTime? cancelUntil;
  final AgreementCancellation? cancellation;

  Journey.fromJson(Map<String, dynamic> j)
    : cancelUntil = _dt(j['cancelUntil']),
      cancellation = j['cancellation'] is Map
          ? AgreementCancellation.fromJson(Map<String, dynamic>.from(j['cancellation']))
          : null,
      lead = j['lead'] is Map
          ? LeadJourney.fromJson(j['lead'] as Map<String, dynamic>)
          : null,
      designer = j['designer'] is Map
          ? DesignerCard.fromJson(j['designer'] as Map<String, dynamic>)
          : null,
      siteManager = j['siteManager'] is Map
          ? DesignerCard.fromJson(Map<String, dynamic>.from(j['siteManager']))
          : null,
      myReview = j['myReview'] is Map
          ? StudioReview.fromJson(Map<String, dynamic>.from(j['myReview']))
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
  final String? registrationNo;
  final String? avatarUrl;
  DesignerCard.fromJson(Map<String, dynamic> j)
    : name = (j['name'] ?? '') as String,
      title = j['title'] as String?,
      phone = j['phone'] as String?,
      registrationNo = j['registrationNo'] as String?,
      avatarUrl = j['avatarUrl'] as String?;
}

class CompanyCard {
  final String name;
  final String? logoUrl;
  final String? city;
  final String? phone;
  final String? email;
  final double? rating;
  final int ratingCount;

  /// Absent when the studio's About is empty.
  final String? tagline;

  /// Public studio page: `/api/public/studios/{slug}`.
  final String? slug;

  /// "COA registered · IIID member"; null when the studio hasn't filled it.
  final String? accreditation;
  CompanyCard.fromJson(Map<String, dynamic> j)
    : name = (j['name'] ?? '') as String,
      tagline = j['tagline'] as String?,
      accreditation = _text(j['accreditation']),
      slug = (j['slug'] as String?)?.trim().isEmpty ?? true ? null : j['slug'] as String,
      logoUrl = j['logoUrl'] as String?,
      city = j['city'] as String?,
      phone = j['phone'] as String?,
      email = j['email'] as String?,
      rating = j['rating'] is num ? _num(j['rating']) : null,
      ratingCount = _int(j['ratingCount']);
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
  final List<Map<String, dynamic>> milestones;

  ProjectSummary.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      name = projectLabel((j['name'] ?? '') as String),
      stage = j['stage'] as String?,
      health = j['health'] as String?,
      designerName = j['designerName'] as String?,
      startDate = _dt(j['startDate']),
      targetDate = _dt(j['targetDate']),
      completionPct = _int(j['completionPct']),
      milestones = _list(j['milestones'], (m) => m);
}

// ---- drawings -------------------------------------------------------------

class Drawing {
  final int id;
  final int? leadId;
  final String? section;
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
      leadId = j['leadId'] is num ? _int(j['leadId']) : null,
      section = j['section'] as String?,
      revisionNumber = j['revisionNumber'] == null
          ? 1
          : _int(j['revisionNumber']),
      previousRevisionId = j['previousRevisionId'] == null
          ? null
          : _int(j['previousRevisionId']),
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
      name = projectLabel((j['name'] ?? '') as String),
      type = (j['type'] ?? '') as String,
      contentType = (j['contentType'] ?? '') as String,
      status = (j['status'] ?? '') as String,
      revisionNumber = j['revisionNumber'] == null
          ? 1
          : _int(j['revisionNumber']),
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

  /// Why the designer sent a new version after one was approved.
  final String? changeNote;
  final DateTime? proposedStartDate;

  Quote.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      changeNote = _text(j['changeNote']),
      proposedStartDate = _dt(j['proposedStartDate']),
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
  final String? section;
  final bool heading;
  final String description;
  final double qty;
  final double rate;
  final int gstPct;
  final double lineTotal;

  QuoteItem.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      category = (j['category'] ?? '') as String,
      section = j['section'] as String?,
      heading = j['heading'] == true,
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
  final int? drawingId;
  final int senderId;
  final String senderName;
  final String senderRole;
  final String body;
  final DateTime? createdAt;
  final DateTime? readAt;

  Message.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      drawingId = j['drawingId'] is num ? _int(j['drawingId']) : null,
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
  final String? shopCategory;
  final String? shopSubCategory;
  final double? mrp;
  final String? material;
  final String? imageUrl;
  final Vendor? vendor;

  /// The maker (catalogue items); show it instead of [vendor] when present.
  final String? brand;

  /// The brand's own product page — reference items only.
  final String? sourceUrl;

  /// False for reference items: no cart, link out to [sourceUrl] instead.
  final bool orderable;

  /// Modular: made to the customer's size, paid online, one piece at a time.
  final bool madeToSize;

  /// The listed size in cm; null when the listing gives none.
  final ModularSize? defaultSize;

  String get maker => brand ?? vendor?.name ?? 'BeSpoke atelier';

  /// Whole-percent discount when [mrp] beats [price], else null.
  int? get discountPercent {
    final m = mrp;
    if (m == null || m <= price || m <= 0) return null;
    final pct = ((1 - price / m) * 100).round();
    return pct > 0 ? pct : null;
  }

  Product.fromJson(Map<String, dynamic> j)
    : spatial = j['spatial'] is Map
          ? Map<String, dynamic>.from(j['spatial'])
          : null,
      id = _int(j['id']),
      name = projectLabel((j['name'] ?? '') as String),
      description = j['description'] as String?,
      category = (j['category'] ?? '') as String,
      roomType = j['roomType'] as String?,
      price = _num(j['price']),
      shopCategory = j['shopCategory'] as String?,
      shopSubCategory = j['shopSubCategory'] as String?,
      mrp = j['mrp'] is num ? _num(j['mrp']) : null,
      material = j['material'] as String?,
      imageUrl = j['imageUrl'] as String?,
      vendor = j['vendor'] is Map
          ? Vendor.fromJson(j['vendor'] as Map<String, dynamic>)
          : null,
      brand = j['brand'] as String?,
      sourceUrl = j['sourceUrl'] as String?,
      orderable = j['orderable'] != false,
      madeToSize = j['madeToSize'] == true,
      defaultSize = j['defaultSize'] is Map
          ? ModularSize.fromJson(j['defaultSize'] as Map<String, dynamic>)
          : null;
}

/// Length × breadth × height in cm; any side may be missing on a listing.
class ModularSize {
  final double? lengthCm;
  final double? breadthCm;
  final double? heightCm;
  const ModularSize(this.lengthCm, this.breadthCm, this.heightCm);

  static double? _cm(Object? v) => v is num ? v.toDouble() : null;
  ModularSize.fromJson(Map<String, dynamic> j)
    : lengthCm = _cm(j['lengthCm']),
      breadthCm = _cm(j['breadthCm']),
      heightCm = _cm(j['heightCm']);

  List<double?> get sides => [lengthCm, breadthCm, heightCm];
  bool get complete => sides.every((v) => v != null);

  Map<String, dynamic> toJson() => {'lengthCm': lengthCm, 'breadthCm': breadthCm, 'heightCm': heightCm};

  /// "160 × 48 × 36 cm" (whole numbers without decimals).
  String get label => '${sides.map((v) => v == null ? '–' : cmText(v)).join(' × ')} cm';

  @override
  bool operator ==(Object other) =>
      other is ModularSize && other.lengthCm == lengthCm && other.breadthCm == breadthCm && other.heightCm == heightCm;

  @override
  int get hashCode => Object.hash(lengthCm, breadthCm, heightCm);
}

String cmText(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

/// "Not sure about the size? Arrange a call": one open call per customer.
class SizeCall {
  final int id;
  final int? productId;
  final String productName;
  final String? phone;
  final String? preferredTime;
  final String status;

  SizeCall.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      productId = j['productId'] is num ? _int(j['productId']) : null,
      productName = (j['productName'] ?? 'this piece') as String,
      phone = j['phone'] as String?,
      preferredTime = j['preferredTime'] as String?,
      status = (j['status'] ?? 'ARRANGED') as String;
}

/// One page of a paged public feed; [total] is the `X-Total-Count` header.
class Paged<T> {
  final List<T> items;
  final int total;
  const Paged(this.items, this.total);
  bool get hasMore => items.length < total;
}

typedef ProductPage = Paged<Product>;

/// "Ring everyone" request — API_CONTRACT_SHOP_CONSULT_LIVE §3A.
class LiveConnect {
  final int id;

  /// PENDING | ACCEPTED | ESCALATED
  final String status;
  final DateTime? expiresAt;

  /// Designers with the CRM open right now.
  final int live;
  final String? designerName;
  final String? studioName;

  LiveConnect.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      status = (j['status'] ?? 'PENDING') as String,
      expiresAt = _dt(j['expiresAt']),
      live = _int(j['live']),
      designerName = j['designerName'] as String?,
      studioName = j['studioName'] as String?;
}

class Vendor {
  final int id;
  final String name;
  final String? city;
  Vendor.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      name = projectLabel((j['name'] ?? '') as String),
      city = j['city'] as String?;
}

class AuthResult {
  final bool newAccount;
  final User? user;
  final int? leadId;
  const AuthResult({this.newAccount = false, this.user, this.leadId});
}

class ProjectContext {
  final int leadId;
  final String name;
  final String stage;
  final ProjectSummary? project;
  final String? studioName;
  final String? studioCity;
  final String? studioLogoUrl;
  final String? city;
  ProjectContext.fromJson(Map<String, dynamic> j)
    : leadId = _int(j['leadId']),
      name = projectLabel((j['name'] ?? '') as String),
      stage = (j['stage'] ?? '') as String,
      project = j['project'] is Map
          ? ProjectSummary.fromJson(Map<String, dynamic>.from(j['project']))
          : null,
      studioName = j['studioName'] as String?,
      studioCity = j['studioCity'] as String?,
      studioLogoUrl = j['studioLogoUrl'] as String?,
      city = j['city'] as String?;
}

class StudioReview {
  final int stars;
  final String? comment;
  final String? authorName;
  final DateTime? updatedAt;

  /// The customer allowed BeSpoke to show it on the designer's page.
  final bool publicOk;
  StudioReview.fromJson(Map<String, dynamic> j)
    : stars = _int(j['stars']),
      publicOk = j['publicOk'] == true,
      comment = j['comment'] as String?,
      authorName = j['authorName'] as String?,
      updatedAt = _dt(j['updatedAt']);
}

class CustomerSchedule {
  final int id;
  final int leadId;
  final String status;
  final String? startDate;
  final String? endDate;
  final List<ScheduleItem> items;
  CustomerSchedule.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      leadId = _int(j['leadId']),
      status = (j['status'] ?? '') as String,
      startDate = j['startDate'] as String?,
      endDate = j['endDate'] as String?,
      items = _list(j['items'], ScheduleItem.fromJson);
  int get completed => items.where((i) => i.status == 'COMPLETED').length;
}

class ScheduleItem {
  final int id;
  final String? section;
  final String label;
  final String status;
  final int orderIndex;
  final String? startDate;
  final String? endDate;
  ScheduleItem.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      section = j['section'] as String?,
      label = (j['label'] ?? '') as String,
      status = (j['status'] ?? '') as String,
      orderIndex = _int(j['orderIndex']),
      startDate = j['startDate'] as String?,
      endDate = j['endDate'] as String?;
}

class SiteVisitFeed {
  final bool preDesignOpen;
  final bool postDesignOpen;
  final String? studio;
  final Map<String, dynamic>? site;
  final List<SiteVisit> visits;
  SiteVisitFeed.fromJson(Map<String, dynamic> j)
    : preDesignOpen = j['preDesignOpen'] == true,
      postDesignOpen = j['postDesignOpen'] == true,
      studio = j['studio'] as String?,
      site = j['site'] is Map ? Map<String, dynamic>.from(j['site']) : null,
      visits = _list(j['visits'], SiteVisit.fromJson);
}

class SiteVisit {
  final Map<String, dynamic> raw;
  final int id;
  final String phase;
  final String purpose;
  final String status;
  final String? assigneeName;
  final String? assigneeTitle;
  final String? assigneePhone;
  final String? findings;
  final String? result;
  final int? drawingId;
  final String? drawingTitle;
  final int punchOpen;
  final int punchTotal;
  final DateTime? preferredAt;
  final DateTime? scheduledAt;
  final DateTime? completedAt;
  final List<VisitPhoto> photos;
  SiteVisit.fromJson(Map<String, dynamic> j)
    : raw = j,
      id = _int(j['id']),
      phase = (j['phase'] ?? '') as String,
      purpose = (j['purpose'] ?? '') as String,
      status = (j['status'] ?? '') as String,
      assigneeName = j['assigneeName'] as String?,
      assigneeTitle = j['assigneeTitle'] as String?,
      assigneePhone = j['assigneePhone'] as String?,
      findings = j['findings'] as String?,
      result = j['result'] as String?,
      drawingId = j['drawingId'] is num ? _int(j['drawingId']) : null,
      drawingTitle = j['drawingTitle'] as String?,
      punchOpen = _int(j['punchOpen']),
      punchTotal = _int(j['punchTotal']),
      preferredAt = _dt(j['preferredAt']),
      scheduledAt = _dt(j['scheduledAt']),
      completedAt = _dt(j['completedAt']),
      photos = _list(j['photos'], VisitPhoto.fromJson);
}

class VisitPhoto {
  final int id;
  final String? caption;
  final String? takenByName;
  final DateTime? capturedAt;
  VisitPhoto.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      caption = j['caption'] as String?,
      takenByName = j['takenByName'] as String?,
      capturedAt = _dt(j['capturedAt']);
}

class PublicDesigner {
  final int id;
  final String name;
  final String? title;
  final String? city;
  final String? avatarUrl;
  final String? bio;
  final int? yearsExperience;
  final String? companyName;
  final String? companySlug;
  final List<String> styles;
  final List<String> portfolioUrls;

  /// Server-reported presence (staging returns it on the public list).
  final bool online;

  // ---- designer flow; every field is absent on older servers ----
  /// BeSpoke rating: only from reviews of handed-over BeSpoke projects.
  final double? rating;
  final int? ratingCount;

  /// Server-counted homes handed over on BeSpoke, and homes the studio shared.
  final int homesOnPlatform;
  final int sharedHomes;

  /// Cost range of delivered homes; the server sends it only from 3 homes up.
  final double? priceMin;
  final double? priceMax;
  final List<DesignerCheck> checks;
  final DesignerFit? fit;

  /// The shared home most like the customer's, for the search card.
  final String? cardPhotoUrl;
  final DesignerPage? page;
  final List<ShowcaseProject> projects;

  PublicDesigner.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      rating = j['rating'] is num ? _num(j['rating']) : null,
      ratingCount = j['ratingCount'] is num ? _int(j['ratingCount']) : null,
      verified = j['verified'] == true,
      replyHours = j['replyHours'] is num ? _int(j['replyHours']) : null,
      google = j['google'] is Map && j['google']['rating'] is num
          ? GoogleRating.fromJson(Map<String, dynamic>.from(j['google']))
          : null,
      homesOnPlatform = _int(j['homesOnPlatform']),
      sharedHomes = _int(j['sharedHomes']),
      priceMin = j['priceMin'] is num ? _num(j['priceMin']) : null,
      priceMax = j['priceMax'] is num ? _num(j['priceMax']) : null,
      checks = _list(j['checks'], DesignerCheck.fromJson),
      fit = j['fit'] is Map ? DesignerFit.fromJson(Map<String, dynamic>.from(j['fit'])) : null,
      cardPhotoUrl = _text(j['cardPhotoUrl']),
      page = j['page'] is Map ? DesignerPage.fromJson(Map<String, dynamic>.from(j['page'])) : null,
      projects = _list(j['projects'], ShowcaseProject.fromJson),
      online = j['online'] == true,
      name = projectLabel((j['name'] ?? '') as String),
      title = j['title'] as String?,
      city = j['city'] as String?,
      avatarUrl = j['avatarUrl'] as String?,
      bio = j['bio'] as String?,
      yearsExperience = j['yearsExperience'] is num
          ? _int(j['yearsExperience'])
          : null,
      companyName = j['companyName'] as String?,
      companySlug = j['companySlug'] as String?,
      styles = (j['styles'] as List? ?? const []).whereType<String>().toList(),
      portfolioUrls = (j['portfolioUrls'] as List? ?? const [])
          .whereType<String>()
          .toList();

  String get firstName => name.trim().split(' ').first;
  /// The studio's identity and business are checked (KYC). Sent by the server.
  final bool verified;

  /// Measured from booking replies: 2, 4 or 24. Absent until there is enough data.
  final int? replyHours;

  /// The studio's Google rating, entered by BeSpoke. Never mixed with [rating].
  final GoogleRating? google;
}

/// Public directory card / profile for a studio. `designers` is filled on
/// the profile endpoint only.
class PublicStudio {
  final int id;
  final String name;
  final String slug;
  final String? city;
  final List<String> operationalCities;
  final String? about;
  final String? logoUrl;
  final String? coverUrl;
  final String? type;
  final int? yearsExperience;
  final List<String> styles;
  final List<String> portfolioUrls;

  /// Image URL → caption ("Living room").
  final Map<String, String> portfolioSections;
  final String? leadName;
  final String? leadTitle;
  final String? leadAvatarUrl;
  final int? teamSize;
  final List<PublicDesigner> designers;

  /// Absent until the studio's first review.
  final double? rating;
  final int? ratingCount;
  final String? tagline;
  final String? accreditation;

  /// BeSpoke has checked the studio's identity and business (KYC). False on
  /// servers that don't send it: an unbacked badge is never shown.
  final bool verified;

  PublicStudio.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      verified = j['verified'] == true,
      rating = j['rating'] is num ? _num(j['rating']) : null,
      ratingCount = j['ratingCount'] is num ? _int(j['ratingCount']) : null,
      tagline = j['tagline'] as String?,
      accreditation = _text(j['accreditation']),
      name = projectLabel((j['name'] ?? '') as String),
      slug = (j['slug'] ?? '') as String,
      city = j['city'] as String?,
      operationalCities = (j['operationalCities'] as List? ?? const [])
          .whereType<String>()
          .toList(),
      about = j['about'] as String?,
      logoUrl = j['logoUrl'] as String?,
      coverUrl = j['coverUrl'] as String?,
      type = j['type'] as String?,
      yearsExperience = j['yearsExperience'] is num
          ? _int(j['yearsExperience'])
          : null,
      styles = (j['styles'] as List? ?? const []).whereType<String>().toList(),
      portfolioUrls = (j['portfolioUrls'] as List? ?? const [])
          .whereType<String>()
          .toList(),
      portfolioSections = {
        for (final e in (j['portfolioSections'] as Map? ?? const {}).entries)
          if (e.value is String) '${e.key}': e.value as String,
      },
      leadName = j['leadName'] as String?,
      leadTitle = j['leadTitle'] as String?,
      leadAvatarUrl = j['leadAvatarUrl'] as String?,
      teamSize = j['teamSize'] is num ? _int(j['teamSize']) : null,
      designers = _list(j['designers'], PublicDesigner.fromJson);

  /// Every city the studio works in, headquarters first.
  List<String> get cities => {?city, ...operationalCities}.toList();
}

/// Studio summary on the public feeds (no customer data is ever returned).
class StudioRef {
  final String name;
  final String? slug;
  final String? logoUrl;
  StudioRef.fromJson(Map<String, dynamic> j)
    : name = (j['name'] ?? '') as String,
      slug = j['slug'] as String?,
      logoUrl = j['logoUrl'] as String?;
}

StudioRef? _studio(dynamic v) =>
    v is Map ? StudioRef.fromJson(Map<String, dynamic>.from(v)) : null;

/// GET /api/public/project-board — one live project (API_CONTRACT_PROJECT_BOARD_CURATED §1).
class ProjectCard {
  final int id;
  final String? propertyType;
  final int? areaSqft;
  final String? city;
  final String? style;
  final StudioRef? studio;
  final String stage;
  final String stageLabel;
  final int stageIndex;
  final int stageCount;

  /// Null until the studio approves a schedule.
  final int? progressPct;
  final DateTime? startDate;
  final DateTime? targetDate;

  /// Non-null finish values only, in display order, with a swatch hex for
  /// wood tone and metal finish when the option has one.
  final List<(String, String?)> finishes;
  final List<BoardMaterial> materials;
  final String? coverImageUrl;
  final int designCount;

  /// 0–1: schedule progress, else how far through the stages.
  double get progress => progressPct != null
      ? progressPct! / 100
      : stageCount == 0 ? 0 : stageIndex / stageCount;

  ProjectCard.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      propertyType = j['propertyType'] as String?,
      areaSqft = j['areaSqft'] is num ? _int(j['areaSqft']) : null,
      city = j['city'] as String?,
      style = j['style'] as String?,
      studio = _studio(j['studio']),
      stage = (j['stage'] ?? '') as String,
      stageLabel = (j['stageLabel'] ?? '') as String,
      stageIndex = _int(j['stageIndex']),
      stageCount = _int(j['stageCount']),
      progressPct = j['progressPct'] is num ? _int(j['progressPct']) : null,
      startDate = _dt(j['startDate']),
      targetDate = _dt(j['targetDate']),
      finishes = [
        if (j['finishes'] case final Map f)
          for (final k in ['colourPalette', 'woodTone', 'metalFinish', 'flooring'])
            if (f[k] is String) (f[k] as String, f['${k}Hex'] as String?),
      ],
      materials = _list(j['materials'], BoardMaterial.fromJson),
      coverImageUrl = j['coverImageUrl'] as String?,
      designCount = _int(j['designCount']);
}

class BoardMaterial {
  final String? brand;
  final String? item;
  final String? category;
  final String? hex;
  final String? imageUrl;
  BoardMaterial.fromJson(Map<String, dynamic> j)
    : brand = j['brand'] as String?,
      item = j['item'] as String?,
      category = j['category'] as String?,
      hex = j['hex'] as String?,
      imageUrl = j['imageUrl'] as String?;
}

/// GET /api/public/curated-spaces — an approved 3D render or mood board (§2).
class CuratedSpace {
  final int id;
  final String imageUrl;

  /// DESIGN_3D | MOOD_BOARD
  final String section;
  final String? space;
  final String? floor;
  final String? propertyType;
  final String? city;
  final String? style;
  final StudioRef? studio;
  final bool customerApproved;
  final bool projectCompleted;
  final DateTime? sharedAt;
  final int? projectId;

  CuratedSpace.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      projectId = j['projectId'] is num ? _int(j['projectId']) : null,
      imageUrl = (j['imageUrl'] ?? '/api/public/curated-spaces/${j['id']}/image') as String,
      section = (j['section'] ?? '') as String,
      space = j['space'] as String?,
      floor = j['floor'] as String?,
      propertyType = j['propertyType'] as String?,
      city = j['city'] as String?,
      style = j['style'] as String?,
      studio = _studio(j['studio']),
      customerApproved = j['customerApproved'] == true,
      projectCompleted = j['projectCompleted'] == true,
      sharedAt = _dt(j['sharedAt']);
}


/// GET /api/shop/rooms — a room card (API_CONTRACT_APP_FOLLOWUPS §1).
class ShopRoom {
  final String roomType;
  final String label;
  final String? imageUrl;
  final int productCount;

  /// Live BeSpoke projects whose brief includes this room.
  final int projectCount;
  ShopRoom.fromJson(Map<String, dynamic> j)
    : roomType = (j['roomType'] ?? '') as String,
      label = (j['label'] ?? '') as String,
      imageUrl = j['imageUrl'] as String?,
      productCount = _int(j['productCount']),
      projectCount = _int(j['projectCount']);
}

/// GET /api/shop/facets — chip counts; a 0-count value is absent.
class ShopFacets {
  final int total;
  final Map<String, int> shopCategories;
  final Map<String, int> shopSubCategories;
  final Map<String, int> brands;
  final Map<String, int> rooms;

  static Map<String, int> _counts(dynamic v) =>
      v is Map ? {for (final e in v.entries) '${e.key}': _int(e.value)} : const {};

  ShopFacets.fromJson(Map<String, dynamic> j)
    : total = _int(j['total']),
      shopCategories = _counts(j['shopCategories']),
      shopSubCategories = _counts(j['shopSubCategories']),
      brands = _counts(j['brands']),
      rooms = _counts(j['rooms']);
}

/// GET /api/public/support-contact — only the keys the admin has set.
class SupportContact {
  final String? email;
  final String? phone;
  final String? whatsapp;
  final String? hours;
  const SupportContact({this.email, this.phone, this.whatsapp, this.hours});
  SupportContact.fromJson(Map<String, dynamic> j)
    : email = j['email'] as String?,
      phone = j['phone'] as String?,
      whatsapp = j['whatsapp'] as String?,
      hours = j['hours'] as String?;
}

/// Swatch hex for a brief finish from the WOOD_TONE / METAL_FINISH options
/// (`note` holds "#8A5A3B"); null for free text or "Mixed …".
String? finishHex(String value) {
  for (final key in ['WOOD_TONE', 'METAL_FINISH']) {
    for (final o in platformOptions[key] ?? const <OptionItem>[]) {
      if ((o.value == value || o.label == value) && (o.note?.startsWith('#') ?? false)) return o.note;
    }
  }
  return null;
}

/// "#RRGGBB" → 0xFFRRGGBB, or null.
int? hexArgb(String? hex) {
  final h = hex?.replaceAll('#', '');
  final v = h == null || h.length != 6 ? null : int.tryParse(h, radix: 16);
  return v == null ? null : 0xFF000000 | v;
}

// ---- designer flow ------------------------------------------------------------

List<String> _strings(dynamic v) => (v as List? ?? const []).whereType<String>().toList();

/// A consultation time as the market's wall clock. The server sends ISO times
/// carrying the market's offset; the digits are shown as sent, never shifted
/// to the phone's zone, so "11:00" means 11:00 where the home is.
DateTime? wallTime(dynamic v) {
  if (v is! String) return null;
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})').firstMatch(v);
  if (m == null) return null;
  return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!), int.parse(m[4]!), int.parse(m[5]!));
}

/// The designer's own page document (`page` on the public designer).
class DesignerPage {
  final String? headline;
  final String? coverUrl;
  final String? quote;
  final bool acceptingProjects;
  final List<String> homeTypes;
  final List<String> serviceAreas;
  final List<String> brands;
  final int? timelineMinDays;
  final int? timelineMaxDays;

  /// "2026-12": the month new work can start.
  final String? availableFrom;
  final List<DesignerFee> fees;
  final List<ShowcasePhoto> portfolio;
  final List<String> languages;
  final List<String> services;

  /// The designer's own reason per brand, by brand name.
  final Map<String, String> brandNotes;

  /// A short film of the designer's work; null when none (or `{}`).
  final Film? film;

  DesignerPage.fromJson(Map<String, dynamic> j)
    : film = j['film'] is Map ? Film.maybe(Map<String, dynamic>.from(j['film'])) : null,
      headline = _text(j['headline']),
      coverUrl = _text(j['coverUrl']),
      quote = _text(j['quote']),
      acceptingProjects = j['acceptingProjects'] != false,
      homeTypes = _strings(j['homeTypes']),
      serviceAreas = _strings(j['serviceAreas']),
      brands = _strings(j['brands']),
      timelineMinDays = j['timelineDays'] is Map && j['timelineDays']['min'] is num
          ? _int(j['timelineDays']['min'])
          : null,
      timelineMaxDays = j['timelineDays'] is Map && j['timelineDays']['max'] is num
          ? _int(j['timelineDays']['max'])
          : null,
      availableFrom = _text(j['availableFrom']),
      fees = _list(j['fees'], DesignerFee.fromJson),
      languages = _strings(j['languages']),
      services = _strings(j['services']),
      brandNotes = {
        for (final n in j['brandNotes'] as List? ?? const [])
          if (n is Map && n['brand'] is String && _text(n['note']) != null) n['brand'] as String: _text(n['note'])!,
      },
      portfolio = _list(j['portfolio'], ShowcasePhoto.fromJson);
}

/// A designer-set fee (markets where designers price their own work).
class DesignerFee {
  final String name;
  final String? label;
  final double? price;
  final String? description;
  DesignerFee.fromJson(Map<String, dynamic> j)
    : name = (j['name'] ?? '') as String,
      label = _text(j['label']),
      price = j['price'] is num ? _num(j['price']) : null,
      description = _text(j['description']);
}

class ShowcasePhoto {
  /// The photo; for a film, its poster.
  final String url;
  final String? room;
  final String? caption;

  /// BEFORE | AFTER | null. A pair is two photos with the same [room].
  final String? stage;
  final String? videoUrl;
  final String? captionsUrl;
  ShowcasePhoto.fromJson(Map<String, dynamic> j)
    : url = (j['url'] ?? '') as String,
      room = _text(j['room']),
      caption = _text(j['caption']),
      stage = _text(j['stage']),
      videoUrl = _text(j['videoUrl']),
      captionsUrl = _text(j['captionsUrl']);

  bool get isBefore => stage == 'BEFORE';
  bool get isAfter => stage == 'AFTER';
  Film? get film => videoUrl == null ? null : Film(videoUrl: videoUrl!, posterUrl: url, captionsUrl: captionsUrl);
}

/// A short clip. Played only when tapped; captions on by default.
class Film {
  final String videoUrl;
  final String? posterUrl;
  final String? captionsUrl;
  final int? seconds;
  const Film({required this.videoUrl, this.posterUrl, this.captionsUrl, this.seconds});

  static Film? maybe(Map<String, dynamic> j) {
    final video = _text(j['videoUrl']);
    return video == null
        ? null
        : Film(
            videoUrl: video,
            posterUrl: _text(j['posterUrl']),
            captionsUrl: _text(j['captionsUrl']),
            seconds: j['seconds'] is num ? _int(j['seconds']) : null,
          );
  }

  /// "0:15 · CC"
  String get badge => [
    if (seconds != null) '0:${seconds!.toString().padLeft(2, '0')}',
    if (captionsUrl != null) 'CC',
  ].join(' · ');
}

class GoogleRating {
  final double rating;
  final int count;
  final String? url;
  GoogleRating.fromJson(Map<String, dynamic> j)
    : rating = _num(j['rating']),
      count = _int(j['count']),
      url = _text(j['url']) ?? _text(j['profileUrl']);
}

/// One line on "Checks on {designer}". DECLARED = submitted, not yet checked.
class DesignerCheck {
  /// IDENTITY, BUSINESS, GST, MEMBERSHIP, or a certificate kind.
  final String? kind;
  final String label;
  final String? detail;
  final String status;
  DesignerCheck.fromJson(Map<String, dynamic> j)
    : kind = _text(j['kind']),
      label = (j['label'] ?? '') as String,
      detail = _text(j['detail']),
      status = (j['status'] ?? 'DECLARED') as String;

  bool get verified => status == 'VERIFIED';

  /// What an unverified check is called: a membership is the studio's own
  /// claim; a certificate is waiting for BeSpoke.
  String get pendingLabel => kind == 'MEMBERSHIP' ? 'Declared by the studio' : 'Being checked';
}

/// How a designer matches the customer's brief. NONE = no brief yet.
class DesignerFit {
  final String level;
  final int likeYours;

  /// For PARTIAL: the mismatch, written by the server.
  final String? reason;
  DesignerFit.fromJson(Map<String, dynamic> j)
    : level = (j['level'] ?? 'NONE') as String,
      likeYours = _int(j['likeYours']),
      reason = _text(j['reason']);

  bool get fits => level == 'FIT';
  bool get partial => level == 'PARTIAL';
}

/// A past home on a designer's profile.
class ShowcaseProject {
  final int id;

  /// STUDIO = shared by the studio, not checked. PLATFORM = handed over on BeSpoke.
  final String source;
  final String title;
  final String? homeType;
  final String? area;
  final String? locality;
  final String? society;
  final String? city;
  final double? costMin;
  final double? costMax;
  final int? durationDays;
  final String? style;
  final String? packageName;
  final String? problem;
  final String? did;
  final String? result;
  final List<String> brands;
  final List<ShowcasePhoto> photos;
  final String? coverUrl;
  final int? designerId;
  final String? designerName;

  ShowcaseProject.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      source = (j['source'] ?? 'STUDIO') as String,
      title = (j['title'] ?? '') as String,
      homeType = _text(j['homeType']),
      // The server sends a number (sq ft or m², per market); older data a string.
      area = j['area'] is num ? '${(j['area'] as num).round()}' : _text(j['area']),
      locality = _text(j['locality']),
      society = _text(j['society']),
      city = _text(j['city']),
      costMin = j['costMin'] is num ? _num(j['costMin']) : null,
      costMax = j['costMax'] is num ? _num(j['costMax']) : null,
      durationDays = j['durationDays'] is num ? _int(j['durationDays']) : null,
      style = _text(j['style']),
      packageName = _text(j['packageName']),
      problem = _text(j['problem']),
      did = _text(j['did']),
      result = _text(j['result']),
      brands = _strings(j['brands']),
      photos = _list(j['photos'], ShowcasePhoto.fromJson),
      coverUrl = _text(j['coverUrl']),
      designerId = j['designerId'] is num ? _int(j['designerId']) : null,
      designerName = _text(j['designerName']);

  bool get onPlatform => source == 'PLATFORM';
  String? get cover => coverUrl ?? photos.firstOrNull?.url;
  List<String> get rooms => {for (final p in photos) ?p.room}.toList();
}

/// A published review of a handed-over BeSpoke project.
class PublicReview {
  final int stars;
  final String? comment;
  final String author;
  final String? city;
  final String? homeType;
  final DateTime? at;
  PublicReview.fromJson(Map<String, dynamic> j)
    : stars = _int(j['stars']),
      comment = _text(j['comment']),
      author = (j['author'] ?? '') as String,
      city = _text(j['city']),
      homeType = _text(j['homeType']),
      at = _dt(j['at']);
}

/// Search results. [legacy] = the server predates the designer flow, so cards
/// carry no fit and booking is unavailable.
class DesignerSearch {
  /// "3BHK · Bengaluru · ₹12–14 L"; null when the customer has no brief.
  final String? brief;
  final List<PublicDesigner> designers;
  final bool legacy;
  const DesignerSearch(this.designers, {this.brief, this.legacy = false});
  DesignerSearch.fromJson(Map<String, dynamic> j)
    : brief = _text(j['brief']),
      designers = _list(j['designers'], PublicDesigner.fromJson),
      legacy = false;
}

class SlotDay {
  final DateTime date;
  final List<Slot> slots;
  SlotDay.fromJson(Map<String, dynamic> j)
    : date = wallTime('${j['date']}T00:00') ?? DateTime(2000),
      slots = _list(j['slots'], Slot.fromJson);
}

class Slot {
  /// Sent back to the server exactly as received.
  final String at;
  final bool taken;
  Slot.fromJson(Map<String, dynamic> j)
    : at = (j['at'] ?? '') as String,
      taken = j['taken'] == true;

  DateTime? get time => wallTime(at);
}

/// A booked first conversation with one designer.
class Consultation {
  final int id;
  final int designerId;
  final String designerName;
  final String? designerAvatarUrl;
  final String? studioName;

  /// SITE_VISIT | VIDEO
  final String format;

  /// REQUESTED | CONFIRMED | DONE | DECLINED | CANCELLED
  final String status;
  final DateTime? slotAt;

  /// The same moment as a real instant (UTC), for calendars.
  final DateTime? slotInstant;
  final int durationMin;
  final String? meetingUrl;

  /// A different time suggested by the designer, awaiting the customer.
  final DateTime? proposedAt;
  final String? declineReason;
  final String? address;
  final ConsultationSummary? summary;

  Consultation.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      designerId = _int(j['designerId']),
      designerName = projectLabel((j['designerName'] ?? '') as String),
      designerAvatarUrl = _text(j['designerAvatarUrl']),
      studioName = _text(j['studioName']),
      format = (j['format'] ?? 'VIDEO') as String,
      status = (j['status'] ?? 'REQUESTED') as String,
      slotAt = wallTime(j['slotAt']),
      slotInstant = j['slotAt'] is String ? DateTime.tryParse(j['slotAt'] as String)?.toUtc() : null,
      durationMin = j['durationMin'] is num ? _int(j['durationMin']) : 30,
      meetingUrl = _text(j['meetingUrl']),
      proposedAt = wallTime(j['proposedAt']),
      declineReason = _text(j['declineReason']),
      address = _text(j['address']),
      summary = j['summary'] is Map
          ? ConsultationSummary.fromJson(Map<String, dynamic>.from(j['summary']))
          : null;

  bool get isVisit => format == 'SITE_VISIT';
  bool get requested => status == 'REQUESTED';
  bool get confirmed => status == 'CONFIRMED';
  bool get done => status == 'DONE';
  bool get declined => status == 'DECLINED';
  bool get active => requested || confirmed;
  String get firstName => designerName.trim().split(' ').first;
}

/// What the designer wrote up after the conversation. Estimates are not binding.
class ConsultationSummary {
  final List<String> discussed;
  final String? recommendation;
  final String? fee;
  final double? buildMin;
  final double? buildMax;
  final String? start;
  final DateTime? sentAt;
  ConsultationSummary.fromJson(Map<String, dynamic> j)
    : discussed = _strings(j['discussed']),
      recommendation = _text(j['recommendation']),
      fee = _text(j['fee']),
      buildMin = j['buildMin'] is num ? _num(j['buildMin']) : null,
      buildMax = j['buildMax'] is num ? _num(j['buildMax']) : null,
      start = _text(j['start']),
      sentAt = _dt(j['sentAt']);
}

class Shortlist {
  final int max;
  final List<ShortlistEntry> entries;

  /// The designer the project is already with, however it got there
  /// (Choose, an older Connect, or BeSpoke routing). Null while undecided.
  final int? assignedDesignerId;
  final String? assignedStudioSlug;
  Shortlist.fromJson(Map<String, dynamic> j)
    : max = j['max'] is num ? _int(j['max']) : 3,
      assignedDesignerId = j['assignedDesignerId'] is num ? _int(j['assignedDesignerId']) : null,
      assignedStudioSlug = _text(j['assignedStudioSlug']),
      entries = _list(j['entries'], ShortlistEntry.fromJson);

  bool has(int designerId) => entries.any((e) => e.designer.id == designerId);
  ShortlistEntry? of(int designerId) => entries.where((e) => e.designer.id == designerId).firstOrNull;
  bool get full => entries.length >= max;
  bool get decided => assignedDesignerId != null || assignedStudioSlug != null;
}

class ShortlistEntry {
  final PublicDesigner designer;

  /// SAVED | CALL_BOOKED | CALL_DONE | CHOSEN
  final String status;
  final Consultation? consultation;
  ShortlistEntry.fromJson(Map<String, dynamic> j)
    : designer = PublicDesigner.fromJson(
        j['designer'] is Map ? Map<String, dynamic>.from(j['designer']) : const {},
      ),
      status = (j['status'] ?? 'SAVED') as String,
      consultation = j['consultation'] is Map
          ? Consultation.fromJson(Map<String, dynamic>.from(j['consultation']))
          : null;

  bool get chosen => status == 'CHOSEN';
}

/// A request to leave the chosen studio inside the market's cancellation
/// window. REQUESTED is not yet COMPLETED, and a refund is a third fact.
class AgreementCancellation {
  final String status;
  final DateTime? requestedAt;
  final DateTime? completedAt;
  final double? refundAmount;
  final DateTime? refundedAt;
  AgreementCancellation.fromJson(Map<String, dynamic> j)
    : status = (j['status'] ?? 'REQUESTED') as String,
      requestedAt = _dt(j['requestedAt']),
      completedAt = _dt(j['completedAt']),
      refundAmount = j['refundAmount'] is num ? _num(j['refundAmount']) : null,
      refundedAt = _dt(j['refundedAt']);

  bool get completed => status == 'COMPLETED';
}

// ---- knowledge centre -----------------------------------------------------------

class KnowledgeCentre {
  final List<KnowledgeCategory> categories;
  final List<Guide> guides;
  const KnowledgeCentre(this.categories, this.guides);
  KnowledgeCentre.fromJson(Map<String, dynamic> j)
    : categories = _list(j['categories'], KnowledgeCategory.fromJson),
      guides = _list(j['guides'], Guide.fromJson);
}

class KnowledgeCategory {
  final String slug;
  final String name;
  final String? imageUrl;
  final List<KnowledgeBrand> brands;
  KnowledgeCategory.fromJson(Map<String, dynamic> j)
    : slug = (j['slug'] ?? '') as String,
      name = (j['name'] ?? '') as String,
      imageUrl = _text(j['imageUrl']),
      brands = _list(j['brands'], KnowledgeBrand.fromJson);
}

class KnowledgeBrand {
  final String name;
  final String? note;
  final String? imageUrl;
  final List<DesignerNote> designerNotes;
  KnowledgeBrand.fromJson(Map<String, dynamic> j)
    : name = (j['name'] ?? '') as String,
      note = _text(j['note']),
      imageUrl = _text(j['imageUrl']),
      designerNotes = _list(j['designerNotes'], DesignerNote.fromJson);
}

/// A designer's own reason for using a brand.
class DesignerNote {
  final int designerId;
  final String designerName;
  final String? avatarUrl;
  final String note;
  DesignerNote.fromJson(Map<String, dynamic> j)
    : designerId = _int(j['designerId']),
      designerName = projectLabel((j['designerName'] ?? '') as String),
      avatarUrl = _text(j['avatarUrl']),
      note = (j['note'] ?? '') as String;
}

class Guide {
  final String slug;
  final String title;
  final String? summary;
  final String? coverUrl;
  final int? readMinutes;
  final String? categorySlug;

  /// Markdown; only on the single-guide call.
  final String? body;
  Guide.fromJson(Map<String, dynamic> j)
    : slug = (j['slug'] ?? '') as String,
      title = (j['title'] ?? '') as String,
      summary = _text(j['summary']),
      coverUrl = _text(j['coverUrl']),
      readMinutes = j['readMinutes'] is num ? _int(j['readMinutes']) : null,
      categorySlug = _text(j['categorySlug']),
      body = _text(j['body']);
}
