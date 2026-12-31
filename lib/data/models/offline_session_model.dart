class OfflineSessionModel {
  final String id;
  final int subjectId;
  final String subjectTitle;
  final DateTime startAt;
  final DateTime stopAt;
  final int studyMs;
  final DateTime createdAt;
  final int retryCount;
  final String? lastError;
  final bool serverStarted;
  final bool needsAttention;
  final String? errorCode;
  final String? studyDate;
  final int? ownerUserId;

  const OfflineSessionModel({
    required this.id,
    required this.subjectId,
    required this.subjectTitle,
    required this.startAt,
    required this.stopAt,
    required this.studyMs,
    required this.createdAt,
    this.retryCount = 0,
    this.lastError,
    this.serverStarted = false,
    this.needsAttention = false,
    this.errorCode,
    this.studyDate,
    this.ownerUserId,
  });

  factory OfflineSessionModel.fromJson(Map<String, dynamic> json) {
    final rawOwner = json['ownerUserId'];
    return OfflineSessionModel(
      id: json['id'] as String,
      subjectId: json['subjectId'] as int,
      subjectTitle: json['subjectTitle'] as String,
      startAt: DateTime.fromMillisecondsSinceEpoch(json['startAt'] as int),
      stopAt: DateTime.fromMillisecondsSinceEpoch(json['stopAt'] as int),
      studyMs: json['studyMs'] as int,
      createdAt: DateTime.fromMillisecondsSinceEpoch(json['createdAt'] as int),
      retryCount: json['retryCount'] as int? ?? 0,
      lastError: json['lastError'] as String?,
      serverStarted: json['serverStarted'] as bool? ?? false,
      needsAttention: json['needsAttention'] as bool? ?? false,
      errorCode: json['errorCode'] as String?,
      studyDate: json['studyDate'] as String?,
      ownerUserId: rawOwner is num ? rawOwner.toInt() : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'subjectId': subjectId,
      'subjectTitle': subjectTitle,
      'startAt': startAt.millisecondsSinceEpoch,
      'stopAt': stopAt.millisecondsSinceEpoch,
      'studyMs': studyMs,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'retryCount': retryCount,
      'lastError': lastError,
      'serverStarted': serverStarted,
      'needsAttention': needsAttention,
      'errorCode': errorCode,
      'studyDate': studyDate,
      if (ownerUserId != null) 'ownerUserId': ownerUserId,
    };
  }

  OfflineSessionModel copyWith({
    String? id,
    int? subjectId,
    String? subjectTitle,
    DateTime? startAt,
    DateTime? stopAt,
    int? studyMs,
    DateTime? createdAt,
    int? retryCount,
    String? lastError,
    bool? serverStarted,
    bool? needsAttention,
    String? errorCode,
    String? studyDate,
    int? ownerUserId,
    bool clearError = false,
  }) {
    return OfflineSessionModel(
      id: id ?? this.id,
      subjectId: subjectId ?? this.subjectId,
      subjectTitle: subjectTitle ?? this.subjectTitle,
      startAt: startAt ?? this.startAt,
      stopAt: stopAt ?? this.stopAt,
      studyMs: studyMs ?? this.studyMs,
      createdAt: createdAt ?? this.createdAt,
      retryCount: retryCount ?? this.retryCount,
      lastError: clearError ? null : (lastError ?? this.lastError),
      serverStarted: serverStarted ?? this.serverStarted,
      needsAttention: needsAttention ?? this.needsAttention,
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
      studyDate: studyDate ?? this.studyDate,
      ownerUserId: ownerUserId ?? this.ownerUserId,
    );
  }
}
