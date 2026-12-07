import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/catalog.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../dt/gifts.dart';
import '../../widgets/common.dart';

/// Gift / Effect / Frame picker for the drawing partner. Returns the gift
/// once it is confirmed and paid for, or null.
Future<GiftItem?> showGiftSheet(BuildContext context,
    {required String partnerName, required int partnerAvatar}) async {
  final pick = await showModalBottomSheet<GiftItem>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) =>
        _GiftSheet(partnerName: partnerName, partnerAvatar: partnerAvatar),
  );
  if (pick == null || !context.mounted) return null;
  final ok = await _confirm(context, pick, partnerName);
  if (ok != true || !context.mounted) return null;
  final app = AppScope.read(context);
  if (!app.spendCoins(pick.price)) return null;
  return pick;
}

Future<bool?> _confirm(BuildContext context, GiftItem g, String partner) {
  final app = AppScope.read(context);
  final enough = app.coins >= g.price;
  return showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(g.emoji, style: const TextStyle(fontSize: 52)),
            const SizedBox(height: 8),
            Text(
                tr(ctx, 'sendGiftQ',
                    {'gift': tr(ctx, g.nameKey), 'name': partner}),
                textAlign: TextAlign.center,
                style: nunito(18, weight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(tr(ctx, 'giftNoRefund'),
                style: nunito(13, weight: FontWeight.w600, color: AppColors.sub)),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.pageBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Text(g.emoji, style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(tr(ctx, g.nameKey),
                        style: nunito(15, weight: FontWeight.w800)),
                  ),
                  _Price(g.price),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                    enough
                        ? Icons.check_circle_rounded
                        : Icons.error_rounded,
                    size: 18,
                    color: enough ? AppColors.switchGreen : AppColors.coral),
                const SizedBox(width: 6),
                Text(
                    tr(ctx, enough ? 'enoughCoins' : 'notEnoughCoins',
                        {'n': '${app.coins}'}),
                    style: nunito(13.5,
                        weight: FontWeight.w700,
                        color: enough
                            ? AppColors.switchGreen
                            : AppColors.coral)),
              ],
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: tr(ctx, 'sendGift'),
              enabled: enough,
              onPressed: () => Navigator.pop(ctx, true),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr(ctx, 'notNow'),
                  style: nunito(15,
                      weight: FontWeight.w800, color: AppColors.blue)),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Price extends StatelessWidget {
  const _Price(this.n);
  final int n;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.coin,
            border: Border.all(color: const Color(0xFFFFE08A), width: 2),
          ),
        ),
        const SizedBox(width: 4),
        Text(_fmt(n),
            style: nunito(13,
                weight: FontWeight.w900, color: const Color(0xFFE09A00))),
      ],
    );
  }
}

String _fmt(int n) {
  final s = '$n';
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

class _GiftSheet extends StatefulWidget {
  const _GiftSheet({required this.partnerName, required this.partnerAvatar});
  final String partnerName;
  final int partnerAvatar;

  @override
  State<_GiftSheet> createState() => _GiftSheetState();
}

class _GiftSheetState extends State<_GiftSheet> {
  GiftKind _tab = GiftKind.gift;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final items = kGifts.where((g) => g.kind == _tab).toList();
    const tabs = [
      (GiftKind.gift, 'tabGift'),
      (GiftKind.effect, 'tabEffect'),
      (GiftKind.frame, 'tabFrame'),
    ];
    return Container(
      height: MediaQuery.of(context).size.height * 0.46,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 6, 0),
              child: Row(
                children: [
                  Emoji(kAvatars[widget.partnerAvatar % kAvatars.length],
                      size: 22),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                        tr(context, 'giftFor', {'name': widget.partnerName}),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: nunito(15, weight: FontWeight.w800)),
                  ),
                  _Price(app.coins),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: AppColors.sub),
                  ),
                ],
              ),
            ),
            Row(
              children: [
                for (final (k, key) in tabs)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        app.tap();
                        setState(() => _tab = k);
                      },
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(tr(context, key),
                                style: nunito(14.5,
                                    weight: FontWeight.w800,
                                    color: k == _tab
                                        ? AppColors.blue
                                        : AppColors.sub)),
                          ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 3,
                            width: k == _tab ? 46 : 0,
                            color: AppColors.blue,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const Divider(height: 1),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.72,
                ),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final g = items[i];
                  final owned = g.kind == GiftKind.frame;
                  return Pressable(
                    onTap: () => Navigator.pop(context, g),
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.pageBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.all(6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (owned)
                            SizedBox(
                              width: 40,
                              height: 40,
                              child: CustomPaint(
                                  painter: RingFramePainter(g.colors)),
                            )
                          else
                            Text(g.emoji, style: const TextStyle(fontSize: 34)),
                          const SizedBox(height: 4),
                          Text(tr(context, g.nameKey),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: nunito(11.5, weight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          _Price(g.price),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
