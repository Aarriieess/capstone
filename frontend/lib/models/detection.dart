class DetectionItem {
  final String label;
  final double confidence;
  final int? ingredientId;
  final String? ingredientName;
  final String? aliasText;
  final List<double>? box;

  const DetectionItem({
    required this.label,
    required this.confidence,
    this.ingredientId,
    this.ingredientName,
    this.aliasText,
    this.box,
  });

  factory DetectionItem.fromJson(Map<String, dynamic> json) {
    return DetectionItem(
      label: json['label'] as String,
      confidence: (json['confidence'] as num).toDouble(),
      ingredientId: json['ingredient_id'] as int?,
      ingredientName: json['ingredient_name'] as String?,
      aliasText: json['alias_text'] as String?,
      box: (json['box'] as List<dynamic>?)
          ?.map((e) => (e as num).toDouble())
          .toList(),
    );
  }

  String get formattedConfidence => '${(confidence * 100).toStringAsFixed(1)}%';

  String get displayName {
    if (ingredientName != null && ingredientName!.trim().isNotEmpty) {
      return ingredientName!;
    }
    final raw = (aliasText != null && aliasText!.trim().isNotEmpty) ? aliasText! : label;
    return raw.replaceAll('_', ' ');
  }
}

class DetectionResponse {
  final List<DetectionItem> detections;
  final int totalDetected;

  const DetectionResponse({
    required this.detections,
    required this.totalDetected,
  });

  factory DetectionResponse.fromJson(Map<String, dynamic> json) {
    final list = json['detections'] as List<dynamic>? ?? [];
    return DetectionResponse(
      detections: list
          .map((item) => DetectionItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      totalDetected: json['total_detected'] as int? ?? 0,
    );
  }
}
