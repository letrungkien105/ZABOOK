// lib/screens/home_screen.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:zalo_app/screens/create_post_screen.dart';
import 'package:zalo_app/widgets/post_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _currentUser = FirebaseAuth.instance.currentUser;

  // 1. Hàm xử lý khi người dùng kéo để làm mới
  Future<void> _handleRefresh() async {
    // Gọi setState để buộc widget tree xây dựng lại,
    // từ đó kích hoạt FutureBuilder chạy lại.
    setState(() {});
    // Thêm một độ trễ nhỏ để người dùng thấy được vòng xoay loading
    await Future.delayed(const Duration(milliseconds: 500));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bảng tin của bạn'),
        actions: [
          // Thêm nút refresh ở góc cho tiện
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _handleRefresh,
          ),
        ],
      ),
      body: _currentUser == null
          ? const Center(child: Text('Vui lòng đăng nhập để xem bảng tin.'))
          // 2. Bọc toàn bộ body bằng RefreshIndicator
          : RefreshIndicator(
              onRefresh: _handleRefresh,
              child: FutureBuilder<DocumentSnapshot>(
                future: FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).get(),
                builder: (context, userSnapshot) {
                  if (userSnapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
                    return const Center(child: Text('Không tìm thấy thông tin người dùng.'));
                  }

                  final userData = userSnapshot.data!.data() as Map<String, dynamic>;
                  final List<dynamic> friendIds = userData['friends'] ?? [];
                  final List<String> feedUserIds = [...friendIds.map((id) => id.toString()), _currentUser!.uid];

                  if (feedUserIds.length <= 1) {
                    return const Center(child: Text('Bảng tin trống. Hãy kết bạn để xem bài đăng của họ!'));
                  }

                  return StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('posts')
                        .where('userId', whereIn: feedUserIds)
                        .orderBy('timestamp', descending: true)
                        .snapshots(),
                    builder: (context, postSnapshot) {
                      if (postSnapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (postSnapshot.hasError) {
                        return Center(child: Text('Đã xảy ra lỗi: ${postSnapshot.error}'));
                      }
                      if (!postSnapshot.hasData || postSnapshot.data!.docs.isEmpty) {
                        return const Center(child: Text('Bạn bè của bạn chưa có bài đăng nào.'));
                      }

                      final posts = postSnapshot.data!.docs;

                      return ListView.builder(
                        // 3. Đảm bảo ListView luôn có thể cuộn
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: posts.length,
                        itemBuilder: (context, index) {
                          return PostCard(post: posts[index]);
                        },
                      );
                    },
                  );
                },
              ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (context) => const CreatePostScreen())),
        child: const Icon(Icons.add),
      ),
    );
  }
}
