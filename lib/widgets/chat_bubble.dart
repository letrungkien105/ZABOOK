// lib/widgets/chat_bubble.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ChatBubble extends StatelessWidget {
  final String message;
  final bool isMe;
  final bool isSystem;
  final String? senderId;
  final Timestamp? timestamp; // Thêm thời gian gửi tin

  const ChatBubble({
    super.key,
    required this.message,
    required this.isMe,
    this.isSystem = false,
    this.senderId,
    this.timestamp,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    // Format thời gian: HH:mm
    final timeString = timestamp != null 
        ? DateFormat('HH:mm').format(timestamp!.toDate()) 
        : '';

    // 1. Xử lý tin nhắn hệ thống
    if (isSystem) {
      return Container(
        alignment: Alignment.center,
        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        child: Text(
          message,
          style: TextStyle(
            color: Colors.grey[500],
            fontSize: 12,
            fontStyle: FontStyle.italic,
          ),
          textAlign: TextAlign.center,
        ),
      );
    }

    // Widget bong bóng chat
    final bubbleContent = Container(
      margin: const EdgeInsets.symmetric(vertical: 2, horizontal: 0),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6), // Tăng padding dưới để chứa time
      decoration: BoxDecoration(
        color: isMe ? theme.colorScheme.primary : theme.colorScheme.surface,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: isMe ? const Radius.circular(16) : const Radius.circular(4),
          bottomRight: isMe ? const Radius.circular(4) : const Radius.circular(16),
        ),
      ),
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.75, // Tăng độ rộng 1 chút
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end, // Căn phải cho nội dung trong bubble
        mainAxisSize: MainAxisSize.min, // Chỉ chiếm không gian cần thiết
        children: [
          Text(
            message,
            style: TextStyle(
              color: isMe ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            timeString,
            style: TextStyle(
              fontSize: 10,
              color: isMe 
                  ? theme.colorScheme.onPrimary.withOpacity(0.7) 
                  : theme.colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
        ],
      ),
    );

    // 2. Xử lý tin nhắn của TÔI
    if (isMe) {
      return Container(
        alignment: Alignment.centerRight,
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        child: bubbleContent,
      );
    }

    // 3. Xử lý tin nhắn của NGƯỜI KHÁC
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (senderId != null)
            FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance.collection('users').doc(senderId).get(),
              builder: (context, snapshot) => const CircleAvatar(
                radius: 14,
                child: Icon(Icons.person, size: 16),
              ),
            )
          else
            const CircleAvatar(radius: 14, child: Icon(Icons.person, size: 16)),

          const SizedBox(width: 8),

          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (senderId != null)
                  FutureBuilder<DocumentSnapshot>(
                    future: FirebaseFirestore.instance.collection('users').doc(senderId).get(),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData || !snapshot.data!.exists) return const SizedBox();
                      final data = snapshot.data!.data() as Map<String, dynamic>;
                      String? displayName = data['displayName'];
                      if (displayName == null || displayName.trim().isEmpty) {
                        displayName = data['email'];
                      }
                      final name = displayName ?? 'Người dùng';
                      return Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 4),
                        child: Text(
                          name,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[400],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      );
                    },
                  ),
                bubbleContent,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
