import 'package:flutter/material.dart';

import '../../core/identity/product_identity.dart';
import '../../services/photos_permission_service.dart';
import '../../theme/app_design.dart';
import '../../theme/context_extensions.dart';
import '../home/main_shell.dart';
import 'onboarding_data.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onComplete});

  final Future<void> Function() onComplete;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _currentPage = 0;

  Future<void> _finish() async {
    // Ask for Photos before the first Capture/Library visit so saving works.
    await PhotosPermissionService.ensureAccess();
    await widget.onComplete();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: AppDesign.motionMedium,
        pageBuilder: (_, _, _) => const MainShell(),
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  void _next() {
    if (_currentPage < onboardingPages.length - 1) {
      _controller.nextPage(
        duration: AppDesign.motionMedium,
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isLastPage = _currentPage == onboardingPages.length - 1;
    final compact = MediaQuery.sizeOf(context).height < 740;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(
                children: [
                  Text(
                    ProductIdentity.shortName.toUpperCase(),
                    style: AppDesign.sectionLabel(palette.accent),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _finish,
                    child: Text(
                      'Skip',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: onboardingPages.length,
                onPageChanged: (index) => setState(() => _currentPage = index),
                itemBuilder: (context, index) {
                  final page = onboardingPages[index];
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          compact ? 8 : 18,
                          24,
                          12,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight - 12,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (index == 0)
                                Padding(
                                  padding: EdgeInsets.only(
                                    bottom: compact ? 12 : 22,
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                      compact ? 18 : 24,
                                    ),
                                    child: Image.asset(
                                      'assets/images/app_icon.png',
                                      width: compact ? 72 : 96,
                                      height: compact ? 72 : 96,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                )
                              else
                                SizedBox(height: compact ? 8 : 20),
                              Text(
                                page.kicker.toUpperCase(),
                                style: AppDesign.sectionLabel(palette.accent),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                page.title,
                                style: AppDesign.displayTitle(palette.textPrimary)
                                    .copyWith(fontSize: compact ? 28 : 34),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                page.description,
                                style: AppDesign.subtitle(palette.textSecondary)
                                    .copyWith(fontSize: 15),
                              ),
                              const SizedBox(height: 22),
                              for (final point in page.points)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Container(
                                          width: 7,
                                          height: 7,
                                          decoration: BoxDecoration(
                                            color: palette.accent,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          point,
                                          style: TextStyle(
                                            color: palette.textPrimary,
                                            fontSize: 15,
                                            height: 1.35,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Row(
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < onboardingPages.length; i++)
                        AnimatedContainer(
                          duration: AppDesign.motionFast,
                          margin: const EdgeInsets.only(right: 6),
                          width: i == _currentPage ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == _currentPage
                                ? palette.accent
                                : palette.indicatorInactive,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                    ],
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _next,
                    child: Text(isLastPage ? 'Enter studio' : 'Continue'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
