// lib/widgets/post_card.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:zalo_app/screens/comments_screen.dart';
import 'package:zalo_app/screens/create_post_screen.dart';
import 'package:zalo_app/screens/profile_screen.dart';

class PostCard extends StatefulWidget {
  final DocumentSnapshot post;

  const PostCard({super.key, required this.post});

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  final currentUser = FirebaseAuth.instance.currentUser!;

  Future<void> _toggleLike() async {
    final postData = widget.post.data() as Map<String, dynamic>;
    final postOwnerId = postData['userId'] ?? '';
    final List likes = postData['likes'] ?? [];
    final isLiked = likes.contains(currentUser.uid);
    try {
      DocumentReference postRef = FirebaseFirestore.instance.collection('posts').doc(widget.post.id);
      if (isLiked) {
        await postRef.update({'likes': FieldValue.arrayRemove([currentUser.uid])});
      } else {
        await postRef.update({'likes': FieldValue.arrayUnion([currentUser.uid])});
        if (currentUser.uid != postOwnerId) {
          await FirebaseFirestore.instance.collection('notifications').add({
            'type': 'like', 'senderId': currentUser.uid, 'receiverId': postOwnerId,
            'postId': widget.post.id, 'timestamp': Timestamp.now(), 'isRead': false,
          });
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã xảy ra lỗi: $e')));
    }
  }

  void _navigateToComments(String postOwnerId) {
    Navigator.of(context).push(MaterialPageRoute(builder: (context) => CommentsScreen(postId: widget.post.id, postOwnerId: postOwnerId)));
  }

  void _navigateToProfile(String userId) {
    Navigator.of(context).push(MaterialPageRoute(builder: (context) => ProfileScreen(userId: userId)));
  }

  Future<void> _deletePost() async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => 
      AlertDialog(
        title: const Text('Xác nhận xóa'),
        content: const Text('Bạn có chắc chắn muốn xóa bài viết này không?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Xóa', style: TextStyle(color: Colors.red))),
        ],
      ));
    if (confirmed ?? false) {
      try {
        await widget.post.reference.delete();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Xóa bài viết thất bại: $e')));
      }
    }
  }

  void _editPost() {
    Navigator.of(context).push(MaterialPageRoute(builder: (context) => CreatePostScreen(postToEdit: widget.post)));
  }

  void _showOptions(BuildContext context) {
    showModalBottomSheet(context: context, builder: (context) =>
      Wrap(children: <Widget>[
        ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Chỉnh sửa bài viết'), onTap: () { Navigator.of(context).pop(); _editPost(); }),
        ListTile(leading: const Icon(Icons.delete_outline, color: Colors.red), title: const Text('Xóa bài viết', style: TextStyle(color: Colors.red)), onTap: () { Navigator.of(context).pop(); _deletePost(); }),
      ]));
  }

  @override
  Widget build(BuildContext context) {
    final postData = widget.post.data() as Map<String, dynamic>;
    final String postOwnerId = postData['userId'] ?? '';
    final bool isMyPost = currentUser.uid == postOwnerId;
    final List likes = postData['likes'] ?? [];
    final bool isLiked = likes.contains(currentUser.uid);
    final String content = postData['content'] ?? '';
    final String imageUrl = postData['imageUrl'] ?? '';
    final Timestamp timestamp = postData['timestamp'] ?? Timestamp.now();

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 10.0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 8),
            child: StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance.collection('users').doc(postOwnerId).snapshots(),
              builder: (context, snapshot) {
                String displayUserName = 'Đang tải...';
                
                if (snapshot.hasData && snapshot.data!.exists) {
                  final userData = snapshot.data!.data() as Map<String, dynamic>;
                  // --- LOGIC MỚI: Ưu tiên tên hiển thị, nếu rỗng thì lấy email ---
                  final String? displayName = userData['displayName'];
                  final String? email = userData['email'];
                  
                  if (displayName != null && displayName.trim().isNotEmpty) {
                    displayUserName = displayName;
                  } else {
                    displayUserName = email ?? 'Người dùng';
                  }
                }

                return Row(
                  children: [
                    GestureDetector(
                      onTap: () => _navigateToProfile(postOwnerId),
                      child: const CircleAvatar(radius: 20, child: Icon(Icons.person, size: 20)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _navigateToProfile(postOwnerId),
                        child: Text(
                          displayUserName, 
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)
                        ),
                      )
                    ),
                    if (isMyPost)
                      IconButton(icon: const Icon(Icons.more_vert), onPressed: () => _showOptions(context)),
                  ],
                );
              }
            ),
          ),

          if (content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(content, style: const TextStyle(fontSize: 15)),
            ),
          if (imageUrl.isNotEmpty)
            Image.network(imageUrl, fit: BoxFit.cover, width: double.infinity),
          
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Row(
              children: [
                IconButton(onPressed: _toggleLike, icon: Icon(isLiked ? Icons.favorite : Icons.favorite_border, color: isLiked ? Colors.red : null, size: 28)),
                IconButton(onPressed: () => _navigateToComments(postOwnerId), icon: const Icon(Icons.chat_bubble_outline, size: 28)),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (likes.isNotEmpty)
                  Text('${likes.length} lượt thích', style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 5),
                Text(timestamp.toDate().toString().substring(0, 16), style: TextStyle(color: Colors.grey[600], fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
