import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/detection.dart';
import '../services/detection_service.dart';
import 'confirmation_screen.dart';

class DetectionScreen extends StatefulWidget {
  const DetectionScreen({super.key});

  static const routeName = '/detection';

  @override
  State<DetectionScreen> createState() => _DetectionScreenState();
}

class _DetectionScreenState extends State<DetectionScreen> {
  final _picker = ImagePicker();
  final _detectionService = DetectionService();

  XFile? _selectedImage;
  Uint8List? _imageBytes;
  bool _isScanning = false;
  DetectionResponse? _results;
  String? _errorMessage;

  Future<void> _pickAndDetect(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (picked == null) return;

      final bytes = await picked.readAsBytes();

      setState(() {
        _selectedImage = picked;
        _imageBytes = bytes;
        _isScanning = true;
        _errorMessage = null;
        _results = null;
      });

      final response = await _detectionService.detectIngredients(picked);

      if (!mounted) return;
      setState(() {
        _results = response;
        _isScanning = false;
      });
    } catch (e) {
      if (!mounted) return;
      final cleanError = e.toString().replaceAll('Exception: ', '');
      setState(() {
        _errorMessage = cleanError;
        _isScanning = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(cleanError),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  void _reset() {
    setState(() {
      _selectedImage = null;
      _imageBytes = null;
      _results = null;
      _errorMessage = null;
      _isScanning = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Ingredients'),
        actions: [
          if (_selectedImage != null && !_isScanning)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Reset',
              onPressed: _reset,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_selectedImage == null) ...[
              _buildEmptyPickerCard(theme),
            ] else ...[
              _buildImagePreviewCard(),
              const SizedBox(height: 16),
              if (_isScanning) _buildScanningIndicator(theme),
              if (_errorMessage != null) _buildErrorCard(theme),
              if (_results != null) _buildResultsSection(theme),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyPickerCard(ThemeData theme) {
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(
          children: [
            Icon(
              Icons.camera_alt_outlined,
              size: 64,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'Identify Fresh Ingredients',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Snap a picture of your ingredients or select from your gallery to detect them with YOLOv8.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              icon: const Icon(Icons.camera_alt),
              label: const Text('Take Photo'),
              onPressed: () => _pickAndDetect(ImageSource.camera),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.photo_library),
              label: const Text('Choose from Gallery'),
              onPressed: () => _pickAndDetect(ImageSource.gallery),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              icon: const Icon(Icons.edit_note_outlined),
              label: const Text('Or Enter Ingredients Manually'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const ConfirmationScreen(
                      initialDetections: [],
                      isManualEntry: true,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePreviewCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        alignment: Alignment.topRight,
        children: [
          Image.memory(
            _imageBytes!,
            height: 240,
            width: double.infinity,
            fit: BoxFit.cover,
          ),
          if (!_isScanning)
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white, size: 20),
                  tooltip: 'Remove Image',
                  onPressed: _reset,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildScanningIndicator(ThemeData theme) {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Scanning ingredients with YOLOv8...',
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Analyzing shapes, textures, and confidence scores',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorCard(ThemeData theme) {
    return Card(
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: theme.colorScheme.error),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _errorMessage!,
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
            ),
            TextButton(
              onPressed: () => _pickAndDetect(ImageSource.gallery),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsSection(ThemeData theme) {
    final detections = _results!.detections;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Detected Ingredients (${_results!.totalDetected})',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.add_a_photo, size: 18),
              label: const Text('Change Photo'),
              onPressed: () => _pickAndDetect(ImageSource.gallery),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (detections.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.search_off, size: 48, color: theme.colorScheme.outline),
                    const SizedBox(height: 8),
                    const Text('No ingredients detected.'),
                    const SizedBox(height: 4),
                    Text(
                      'Try bringing the camera closer or using better lighting.',
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: detections.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = detections[index];
              final isHighConfidence = item.confidence >= 0.70;

              return Card(
                elevation: 0,
                color: theme.colorScheme.surfaceContainerLow,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: isHighConfidence
                        ? theme.colorScheme.primary.withValues(alpha: 0.3)
                        : theme.colorScheme.outlineVariant,
                  ),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isHighConfidence
                        ? theme.colorScheme.primaryContainer
                        : theme.colorScheme.surfaceContainerHighest,
                    child: Icon(
                      Icons.restaurant,
                      color: isHighConfidence
                          ? theme.colorScheme.onPrimaryContainer
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  title: Text(
                    item.displayName,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  subtitle: Row(
                    children: [
                      Icon(
                        isHighConfidence ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                        size: 14,
                        color: isHighConfidence ? Colors.green.shade700 : Colors.orange.shade800,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isHighConfidence ? 'Detected' : 'Needs review',
                        style: TextStyle(
                          color: isHighConfidence ? Colors.green.shade700 : Colors.orange.shade800,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  trailing: Chip(
                    label: Text(
                      item.formattedConfidence,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isHighConfidence ? Colors.green.shade800 : Colors.orange.shade800,
                      ),
                    ),
                    backgroundColor: isHighConfidence
                        ? Colors.green.shade50
                        : Colors.orange.shade50,
                    side: BorderSide(
                      color: isHighConfidence
                          ? Colors.green.shade200
                          : Colors.orange.shade200,
                    ),
                  ),
                ),
              );
            },
          ),
        if (detections.isNotEmpty) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => ConfirmationScreen(
                      initialDetections: detections,
                      imageBytes: _imageBytes,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.arrow_forward),
              label: const Text('Review & Confirm Ingredients'),
            ),
          ),
        ],
      ],
    );
  }
}
