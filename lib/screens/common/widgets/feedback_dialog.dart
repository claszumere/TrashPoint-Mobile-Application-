/* import 'package:flutter/material.dart';
import 'package:trash_point/core/services/supabase_service.dart';

class FeedbackDialog extends StatefulWidget {
  final String qrData;
  const FeedbackDialog({super.key, required this.qrData});

  @override
  State<FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<FeedbackDialog> {
  final TextEditingController _feedbackController = TextEditingController();
  bool _isSubmitting = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Text('Submit Feedback'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // QR Info
          Text(
            'QR Code: ${widget.qrData}',
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 10),

          // Feedback field
          TextField(
            controller: _feedbackController,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText:
                  'Describe the issue (e.g. unsegregated trash, misplaced bin, etc.)',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        // Cancel
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),

        // Send Button
        ElevatedButton(
          onPressed: _isSubmitting
              ? null
              : () async {
                  final feedbackText = _feedbackController.text.trim();
                  if (feedbackText.isEmpty) return;

                  setState(() => _isSubmitting = true);

                  try {
                    await SupabaseService.insertFeedback(
                      qrData: widget.qrData,
                      message: feedbackText,
                    );

                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Feedback successfully sent to admin!'),
                        backgroundColor: Colors.green,
                      ),
                    );

                    Navigator.pop(context);
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Error submitting feedback: $e'),
                          backgroundColor: Colors.redAccent,
                        ),
                      );
                    }
                  } finally {
                    if (mounted) setState(() => _isSubmitting = false);
                  }
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: theme.colorScheme.primary,
          ),
          child: _isSubmitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Text('Send'),
        ),
      ],
    );
  }
} */