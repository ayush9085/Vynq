import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme.dart';
import '../../utils/vynk_images.dart';
import '../../widgets/vynk_components.dart';

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});

  final List<Map<String, String>> _chats = const [
    {
      'id': '101',
      'name': 'Sophia Chen',
      'mbti': 'ENFP',
      'lastMessage': 'That MBTI match score was so spot on! 😮',
      'time': '2m ago',
      'unread': '2',
    },
    {
      'id': '102',
      'name': 'Alex Rivera',
      'mbti': 'INFJ',
      'lastMessage': 'Are you free for coffee or a walk this weekend?',
      'time': '1h ago',
      'unread': '0',
    },
    {
      'id': '103',
      'name': 'Maya Lin',
      'mbti': 'ENTP',
      'lastMessage': 'Hahaha totally agree with your take on that!',
      'time': 'Yesterday',
      'unread': '0',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        backgroundColor: VynkColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          'Messages',
          style: GoogleFonts.outfit(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 22,
          ),
        ),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _chats.length,
        itemBuilder: (context, index) {
          final chat = _chats[index];
          final hasUnread = chat['unread'] != '0';

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: VynkColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: hasUnread
                    ? VynkColors.primary.withValues(alpha: 0.35)
                    : Colors.white.withValues(alpha: 0.06),
                width: hasUnread ? 1.5 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: Stack(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: VynkColors.surfaceLight,
                    backgroundImage: NetworkImage(
                      VynkImages.profileThumb(chat['name']!),
                    ),
                  ),
                  if (hasUnread)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          gradient: VynkColors.heroGradient,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: VynkColors.surface, width: 2),
                        ),
                        child: Text(
                          chat['unread']!,
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      chat['name']!,
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  VynkPersonalityBadge(
                    mbti: chat['mbti']!,
                    fontSize: 10,
                  ),
                ],
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  chat['lastMessage']!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    color: hasUnread ? Colors.white : VynkColors.textSecondary,
                    fontWeight: hasUnread ? FontWeight.w600 : FontWeight.normal,
                    fontSize: 13,
                  ),
                ),
              ),
              trailing: Text(
                chat['time']!,
                style: GoogleFonts.outfit(
                  color: VynkColors.textMuted,
                  fontSize: 11,
                ),
              ),
              onTap: () {
                context.push('/chat/${chat['id']}', extra: {
                  'name': chat['name']!,
                  'mbti': chat['mbti']!,
                });
              },
            ),
          );
        },
      ),
    );
  }
}
