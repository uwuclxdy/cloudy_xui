// CloudyInfoTable: the key-value / metadata table (components.css
// "---- Key-value / metadata table ----"). A mono value column next to a fixed
// 140px sentence-case key column, rows divided by a line-soft hairline that
// drops on the last row.
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// One widget for the key-value / metadata table.
///
/// ```dart
/// CloudyInfoTable(
///   rows: const [
///     (key: 'Branch', value: 'main'),
///     (key: 'Commit', value: '3f8a2c1'),
///   ],
/// )
/// ```
class CloudyInfoTable extends StatelessWidget {
  /// Constructs a [CloudyInfoTable].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyInfoTable({required this.rows, super.key});

  /// The key-value rows, in order.
  final List<({String key, String value})> rows;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyReadingOrder(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, row) in rows.indexed)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: CloudySpace.s3,
                vertical: 8,
              ),
              decoration: i < rows.length - 1
                  ? BoxDecoration(
                      border: Border(bottom: BorderSide(color: p.lineSoft)),
                    )
                  : null,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 140,
                    child: Text(
                      row.key,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.clip,
                      style: CloudyType.xs.copyWith(
                        height: 1.5,
                        color: p.text4,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      row.value,
                      key: ValueKey('cloudyInfoValue$i'),
                      style: CloudyType.data.copyWith(
                        height: 1.5,
                        color: p.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
