import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_state.dart';
import '../../core/catalog.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../widgets/anim.dart';
import '../../widgets/avatar.dart';
import '../../widgets/common.dart';
import 'age_screen.dart';

/// Pick your avatar: tap + to use a photo, or choose one of the avatars.
class AvatarScreen extends StatefulWidget {
  const AvatarScreen({super.key});

  @override
  State<AvatarScreen> createState() => _AvatarScreenState();
}

class _AvatarScreenState extends State<AvatarScreen> {
  bool _picking = false;

  Future<void> _pickPhoto() async {
    if (_picking) return;
    final s = AppScope.read(context);
    s.tap();
    setState(() => _picking = true);
    try {
      final x = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 512,
          maxHeight: 512,
          imageQuality: 85);
      if (x != null && s.docsDir.isNotEmpty) {
        final name =
            'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
        await File(x.path).copy('${s.docsDir}/$name');
        final old = s.avatarPhotoPath;
        s.setAvatarPhoto(name);
        if (old != null) {
          try {
            File(old).deleteSync();
          } catch (_) {}
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(tr(context, 'photoFailed'))));
      }
    }
    if (mounted) setState(() => _picking = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Scaffold(
      body: BrushBackground(
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 18),
              // Big avatar with the + badge
              StaggerIn(
                fromScale: 0.5,
                child: GestureDetector(
                  onTap: _pickPhoto,
                  child: SizedBox(
                    width: 132,
                    height: 132,
                    child: Stack(
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          transitionBuilder: (c, a) => ScaleTransition(
                              scale: CurvedAnimation(
                                  parent: a, curve: Curves.easeOutBack),
                              child: c),
                          child: Container(
                            key: ValueKey(
                                '${s.avatarIndex}|${s.avatarPhoto}'),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                    color: Color(0x22000000), blurRadius: 14)
                              ],
                            ),
                            child: const MyAvatar(size: 128, showFrame: false),
                          ),
                        ),
                        Positioned(
                          right: 4,
                          bottom: 6,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AppColors.selectBlue,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                            ),
                            child: _picking
                                ? const Padding(
                                    padding: EdgeInsets.all(7),
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.add_rounded,
                                    color: Colors.white, size: 22),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              StaggerIn(
                index: 2,
                child: Text(tr(context, 'avatarUpload'),
                    style: nunito(17, weight: FontWeight.w800)),
              ),
              const SizedBox(height: 4),
              StaggerIn(
                index: 3,
                child: Text(tr(context, 'avatarOr'),
                    style: nunito(14,
                        weight: FontWeight.w600, color: AppColors.sub)),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(26, 8, 26, 12),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                  ),
                  itemCount: kAvatars.length,
                  itemBuilder: (context, i) {
                    final sel = s.avatarPhoto == null && s.avatarIndex == i;
                    return StaggerIn(
                      index: i,
                      step: const Duration(milliseconds: 35),
                      delay: const Duration(milliseconds: 250),
                      fromScale: 0.4,
                      offset: Offset.zero,
                      child: GestureDetector(
                        onTap: () {
                          s.tap();
                          s.setAvatar(i);
                        },
                        child: AnimatedScale(
                          scale: sel ? 1.08 : 1,
                          duration: const Duration(milliseconds: 200),
                          child: Stack(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: sel
                                          ? AppColors.selectBlue
                                          : Colors.transparent,
                                      width: 3),
                                  boxShadow: const [
                                    BoxShadow(
                                        color: Color(0x14000000),
                                        blurRadius: 6,
                                        offset: Offset(0, 2)),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: Emoji(kAvatars[i], size: 36),
                              ),
                              if (sel)
                                const Positioned(
                                  right: 0,
                                  top: 0,
                                  child: Icon(Icons.check_circle_rounded,
                                      color: AppColors.switchGreen, size: 22),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
                child: PrimaryButton(
                  label: tr(context, 'continue'),
                  onPressed: () => Navigator.of(context)
                      .push(fadeRoute(const AgeScreen())),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
