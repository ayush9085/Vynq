import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/api_models.dart';
import '../../motion.dart';
import '../../theme.dart';
import '../../utils/vynk_images.dart';
import '../../widgets/vynk_components.dart';

class LikesScreen extends StatefulWidget {
  const LikesScreen({super.key});

  @override
  State<LikesScreen> createState() => _LikesScreenState();
}

class _LikesScreenState extends State<LikesScreen> {
  final List<Map<String, String>> _likes = [
    {
      'id': '1',
      'name': 'Sophia Chen',
      'age': '22',
      'mbti': 'ENFP',
      'bio': 'Creative soul & cold brew devotee ☕✨',
      'compatibility': '94',
    },
    {
      'id': '2',
      'name': 'Alex Rivera',
      'age': '24',
      'mbti': 'INFJ',
      'bio': 'Late night philosophy & indie vinyl 🎧',
      'compatibility': '98',
    },
    {
      'id': '3',
      'name': 'Maya Lin',
      'age': '21',
      'mbti': 'ENTP',
      'bio': 'Spontaneous road trips & museum hopping 🚗💨',
      'compatibility': '89',
    },
    {
      'id': '4',
      'name': 'David Kim',
      'age': '25',
      'mbti': 'INTJ',
      'bio': 'Architecture, code & stargazing 🔭',
      'compatibility': '92',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final reduce = VynkMotion.reduceMotion(context);

    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        backgroundColor: VynkColors.background,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleSpacing: 20,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: VynkColors.heroGradient,
              ),
              child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 12),
            Text(
              'Likes You',
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 22,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: VynkColors.primary.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: VynkAnimatedCounter(
                value: _likes.length,
                style: GoogleFonts.outfit(
                  color: VynkColors.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
      body: _likes.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.favorite_border_rounded,
                      size: 56,
                      color: VynkColors.textMuted,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'No likes yet',
                      style: GoogleFonts.outfit(
                        color: VynkColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Complete your personality profile to attract more matches!',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        color: VynkColors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: _likes.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.72,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
              ),
              itemBuilder: (context, index) {
                final item = _likes[index];
                final score = int.tryParse(item['compatibility'] ?? '85') ?? 85;
                final name = item['name'] ?? 'User';
                final age = item['age'] ?? '';
                final mbti = item['mbti'] ?? 'ENFP';
                final bio = item['bio'] ?? '';

                Widget card = VynkScaleTap(
                  semanticLabel: '$name, $age, $mbti, $score% compatibility',
                  onTap: () {
                    final matchItem = MatchItem(
                      matchUserId: item['id'] ?? '$index',
                      name: name,
                      mbti: mbti,
                      compatibilityScore: score.toDouble(),
                      sharedInterests: const ['Music', 'Coffee', 'Art', 'Travel'],
                      explanation: bio.isNotEmpty
                          ? bio
                          : 'High chemistry based on Myers-Briggs personality dynamics.',
                      reasons: const [
                        'Shared intuitive perception',
                        'Complementary communication styles',
                      ],
                    );
                    context.push('/home/match-detail', extra: matchItem);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: VynkColors.card,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.1),
                        width: 1,
                      ),
                      boxShadow: VynkColors.surfaceShadow(
                        opacity: 0.35,
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CachedNetworkImage(
                              imageUrl: VynkImages.profilePortrait(name),
                              fit: BoxFit.cover,
                              placeholder: (ctx, url) => const VynkSkeletonBox(
                                height: double.infinity,
                                borderRadius: 24,
                              ),
                              errorWidget: (ctx, url, err) => Container(
                                decoration: const BoxDecoration(
                                  gradient: VynkColors.cardGradient,
                                ),
                                child: const Icon(
                                  Icons.person_rounded,
                                  color: VynkColors.primary,
                                  size: 40,
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  stops: const [0.3, 0.7, 1.0],
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.35),
                                    Colors.black.withValues(alpha: 0.92),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 10,
                            right: 10,
                            child: VynkCompatibilityBadge(score: score),
                          ),
                          Positioned(
                            bottom: 12,
                            left: 12,
                            right: 12,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$name, $age',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                VynkPersonalityBadge(
                                  mbti: mbti,
                                  fontSize: 10,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  bio,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    color: VynkColors.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );

                if (!reduce) {
                  card = card
                      .animate()
                      .fadeIn(
                        delay: VynkMotion.staggerDelay(context, index),
                        duration: VynkMotion.normal,
                        curve: VynkMotion.easeOut,
                      )
                      .slideY(begin: 0.05, end: 0, curve: VynkMotion.easeOut);
                }
                return card;
              },
            ),
    );
  }
}
