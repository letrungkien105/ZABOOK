// lib/screens/comments_screen.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class CommentsScreen extends StatefulWidget {
  final String postId;
  final String postOwnerId;

  const CommentsScreen({super.key, required this.postId, required this.postOwnerId});

  @override
  State<CommentsScreen> createState() => _CommentsScreenState();
}

class _CommentsScreenState extends State<CommentsScreen> {
  final _commentController = TextEditingController();
  final _currentUser = FirebaseAuth.instance.currentUser!;

  Future<void> _postComment() async {
    if (_commentController.text.trim().isEmpty) return;

    final messageContent = _commentController.text.trim();
    _commentController.clear();

    try {
      // Vẫn lưu tên hiện tại vào comment làm dữ liệu backup
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(_currentUser.uid).get();
      final userData = userDoc.data();
      
      String userName = 'Ẩn danh';
      if (userData != null) {
        final String? displayName = userData['displayName'];
        final String? email = userData['email'];
        if (displayName != null && displayName.trim().isNotEmpty) {
          userName = displayName;
        } else {
          userName = email ?? 'Người dùng';
        }
      }

      await FirebaseFirestore.instance.collection('posts').doc(widget.postId).collection('comments').add({
        'content': messageContent,
        'senderId': _currentUser.uid,
        'senderName': userName,
        'timestamp': Timestamp.now(),
      });

      if (_currentUser.uid != widget.postOwnerId) {
        await FirebaseFirestore.instance.collection('notifications').add({
          'type': 'comment',
          'senderId': _currentUser.uid,
          'receiverId': widget.postOwnerId,
          'postId': widget.postId,
          'content': messageContent,
          'timestamp': Timestamp.now(),
          'isRead': false,
        });
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gửi bình luận thất bại: $e')));
    }
  }

  Future<void> _deleteComment(String commentId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xác nhận xóa'),
        content: const Text('Bạn có chắc chắn muốn xóa bình luận này không?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Xóa', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirmed ?? false) {
      try {
        await FirebaseFirestore.instance.collection('posts').doc(widget.postId).collection('comments').doc(commentId).delete();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Xóa thất bại: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bình luận')),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('posts').doc(widget.postId).collection('comments').orderBy('timestamp', descending: false).snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Center(child: Text('Chưa có bình luận nào.'));
                
                return ListView.builder(
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    final commentDoc = snapshot.data!.docs[index];
                    final commentData = commentDoc.data() as Map<String, dynamic>;
                    final commentOwnerId = commentData['senderId'] ?? '';
                    final canDelete = _currentUser.uid == widget.postOwnerId || _currentUser.uid == commentOwnerId;

                    // --- LOGIC MỚI: Lấy thông tin người dùng Realtime ---
                    return StreamBuilder<DocumentSnapshot>(
                      stream: FirebaseFirestore.instance.collection('users').doc(commentOwnerId).snapshots(),
                      builder: (context, userSnapshot) {
                        String displayName = commentData['senderName'] ?? 'Ẩn danh'; // Giá trị mặc định cũ
                        
                        if (userSnapshot.hasData && userSnapshot.data!.exists) {
                           final userData = userSnapshot.data!.data() as Map<String, dynamic>;
                           final String? name = userData['displayName'];
                           final String? email = userData['email'];
                           
                           // Ưu tiên Tên hiển thị -> Email
                           if (name != null && name.trim().isNotEmpty) {
                             displayName = name;
                           } else {
                             displayName = email ?? 'Người dùng';
                           }
                        }

                        return ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.person)),
                          title: Text(displayName, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(commentData['content'] ?? ''),
                          trailing: canDelete
                              ? IconButton(icon: const Icon(Icons.delete_outline, color: Colors.grey), onPressed: () => _deleteComment(commentDoc.id))
                              : null,
                        );
                      }
                    );
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                Expanded(child: TextField(controller: _commentController, decoration: const InputDecoration(hintText: 'Viết bình luận...'), onSubmitted: (_) => _postComment())),
                IconButton(icon: const Icon(Icons.send), onPressed: _postComment),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
