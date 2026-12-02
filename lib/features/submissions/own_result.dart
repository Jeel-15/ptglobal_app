import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';

/// The student's own jury result on an upload contest: the same "Your result"
/// block the website shows under the entry.
class OwnResult extends StatelessWidget {
  const OwnResult({super.key, required this.data, required this.onCertificate});

  /// Body of `GET /contests/{uuid}/submission`.
  final Map<String, dynamic> data;
  final void Function(String uuid) onCertificate;

  static String _n(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toString();

  @override
  Widget build(BuildContext context) {
    if (asMap(data['submission']).isEmpty) return const SizedBox.shrink();
    final r = asMap(data['result']);
    final note = PtgText.body(14, color: Ptg.muted, weight: 700);
    if (!asBool(data['results_published'])) {
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Text(
          'Official score and rank appear here after organisers publish results.',
          style: note,
        ),
      );
    }
    if (r.isEmpty) return const SizedBox.shrink();
    final avg = asDouble(r['avg']);
    final max = asDouble(r['max_score']);
    final percent = asDouble(r['percent']);
    final rank = asInt(r['rank']);
    final category = asStr(r['category']);
    final uuid = asStr(asMap(r['certificate'])['uuid']);
    final line = PtgText.body(15, weight: 800);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Ptg.tintOrange,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your result', style: PtgText.display(17, weight: 700)),
          const SizedBox(height: 6),
          if (avg != null) ...[
            Text(
              'Jury score: ${_n(avg)}'
              '${max != null && max > 0 ? ' / ${_n(max)}' : ''}'
              '${percent != null ? ' (${_n(percent)}%)' : ''}',
              style: line,
            ),
            if (rank != null)
              Text(
                'Category rank: #$rank'
                '${category != null ? ' · $category' : ''}',
                style: line,
              ),
          ] else
            Text(
              'Results are published. Your entry did not receive a compiled jury score.',
              style: note,
            ),
          if (asBool(r['is_winner']))
            Text('Winner #${asInt(r['winner_rank']) ?? ''}', style: line),
          if (uuid != null) ...[
            const SizedBox(height: 10),
            ChunkyButton.secondary(
              label: 'View certificate',
              icon: Icons.workspace_premium_rounded,
              height: 46,
              onPressed: () => onCertificate(uuid),
            ),
          ],
        ],
      ),
    );
  }
}
