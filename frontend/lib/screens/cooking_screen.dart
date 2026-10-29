import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/recipe_detail.dart';

class CookingScreen extends StatefulWidget {
  final RecipeDetail recipe;

  const CookingScreen({
    super.key,
    required this.recipe,
  });

  @override
  State<CookingScreen> createState() => _CookingScreenState();
}

class _CookingScreenState extends State<CookingScreen> {
  final Set<int> _checkedIngredients = {};

  Future<void> _launchVideo(String url) async {
    final uri = Uri.parse(url);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not open YouTube video.')),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to launch video player.')),
        );
      }
    }
  }

  void _confirmStartOver() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Start Over?'),
        content: const Text(
          'This will end your cooking session and return to the home screen. Your ingredient scan session will reset.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              // Pop back to the very first screen (Home)
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Start Over'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recipe = widget.recipe;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _confirmStartOver();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(recipe.name),
          automaticallyImplyLeading: false,
          actions: [
            TextButton.icon(
              onPressed: _confirmStartOver,
              icon: const Icon(Icons.refresh),
              label: const Text('Start Over'),
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Header Card
              _buildHeaderBanner(theme),
              const SizedBox(height: 16),

              // Video Player / Fallback Card
              if (recipe.video != null) ...[
                _buildVideoSection(theme, recipe.video!),
                const SizedBox(height: 20),
              ],

              // Final Ingredient Checklist
              _buildIngredientsChecklist(theme),
              const SizedBox(height: 24),

              // Step-by-Step Cooking Instructions
              _buildInstructionsSection(theme),
              const SizedBox(height: 32),

              // Bottom Start Over Action Button
              Center(
                child: OutlinedButton.icon(
                  onPressed: _confirmStartOver,
                  icon: const Icon(Icons.home_outlined),
                  label: const Text('Finish Cooking & Return Home'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  ),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderBanner(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.primaryContainer),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: theme.colorScheme.primary,
            foregroundColor: theme.colorScheme.onPrimary,
            radius: 24,
            child: const Icon(Icons.restaurant, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.recipe.name,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.recipe.desiredServings} Servings • ${widget.recipe.cookTimeMinutes} mins • ${widget.recipe.difficulty}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoSection(ThemeData theme, RecipeVideo video) {
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (video.thumbnailUrl != null && video.thumbnailUrl!.isNotEmpty)
            Stack(
              alignment: Alignment.center,
              children: [
                Image.network(
                  video.thumbnailUrl!,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (ctx, err, stack) => Container(
                    height: 140,
                    color: Colors.black87,
                    child: const Center(
                      child: Icon(Icons.smart_display_outlined, size: 48, color: Colors.white70),
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => _launchVideo(video.videoUrl),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(color: Colors.black45, blurRadius: 10),
                      ],
                    ),
                    child: const Icon(Icons.play_arrow, size: 36, color: Colors.white),
                  ),
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        video.videoTitle ?? 'Cooking Tutorial Video',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (video.channelName != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          video.channelName!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: () => _launchVideo(video.videoUrl),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Watch'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIngredientsChecklist(ThemeData theme) {
    final allItems = [
      ...widget.recipe.availableIngredients,
      ...widget.recipe.missingCoreIngredients,
      ...widget.recipe.missingOptionalIngredients,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Ingredients (${_checkedIngredients.length}/${allItems.length} Ready)',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  if (_checkedIngredients.length == allItems.length) {
                    _checkedIngredients.clear();
                  } else {
                    _checkedIngredients.addAll(allItems.map((e) => e.recipeIngredientId));
                  }
                });
              },
              child: Text(_checkedIngredients.length == allItems.length ? 'Uncheck All' : 'Check All'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            children: allItems.map((item) {
              final isChecked = _checkedIngredients.contains(item.recipeIngredientId);
              final isSubstituted = item.status == 'SUBSTITUTED' && item.selectedSubstitute != null;
              final isAvailable = item.status == 'AVAILABLE';

              return CheckboxListTile(
                value: isChecked,
                onChanged: (val) {
                  setState(() {
                    if (val == true) {
                      _checkedIngredients.add(item.recipeIngredientId);
                    } else {
                      _checkedIngredients.remove(item.recipeIngredientId);
                    }
                  });
                },
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        isSubstituted
                            ? '${item.selectedSubstitute!.name} (substituting ${item.name})'
                            : item.name,
                        style: TextStyle(
                          decoration: isChecked ? TextDecoration.lineThrough : null,
                          color: isChecked ? theme.colorScheme.outline : null,
                          fontWeight: isSubstituted ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Status Badge: Available, To Buy, or Substituted
                    if (isSubstituted)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Replaced',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      )
                    else if (isAvailable)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Text(
                          'In Pantry',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade800,
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.amber.shade300),
                        ),
                        child: Text(
                          'To Buy',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.amber.shade900,
                          ),
                        ),
                      ),
                    if (!item.isCoreIngredient) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Optional',
                          style: TextStyle(fontSize: 10, color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ],
                ),
                subtitle: Text(
                  isSubstituted
                      ? item.selectedSubstitute!.displayQuantity
                      : item.displayQuantity,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isChecked ? theme.colorScheme.outline : theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildInstructionsSection(ThemeData theme) {
    final steps = widget.recipe.instructions ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Cooking Steps (${steps.length})',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        if (steps.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text('No written steps provided for this recipe. Follow along with the video tutorial above!'),
          )
        else
          ...List.generate(steps.length, (index) {
            final stepNumber = index + 1;
            final stepText = steps[index];

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 13,
                    backgroundColor: theme.colorScheme.primary,
                    foregroundColor: theme.colorScheme.onPrimary,
                    child: Text(
                      '$stepNumber',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      stepText,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}
