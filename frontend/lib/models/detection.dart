class DetectionItem {
  final String label;
  final double confidence;
  final int? ingredientId;
  final String? aliasText;
  final List<double>? box;

  const DetectionItem({
    required this.label,
    required this.confidence,
    this.ingredientId,
    this.aliasText,
    this.box,
  });

  factory DetectionItem.fromJson(Map<String, dynamic> json) {
    return DetectionItem(
      label: json['label'] as String,
      confidence: (json['confidence'] as num).toDouble(),
      ingredientId: json['ingredient_id'] as int?,
      aliasText: json['alias_text'] as String?,
      box: (json['box'] as List<dynamic>?)
          ?.map((e) => (e as num).toDouble())
          .toList(),
    );
  }

  String get formattedConfidence => '${(confidence * 100).toStringAsFixed(1)}%';

  String get displayName =>
      aliasText ?? label;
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
