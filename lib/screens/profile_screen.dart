// lib/screens/profile_screen.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:zalo_app/screens/chat_screen.dart';
import 'package:zalo_app/widgets/post_card.dart';

class ProfileScreen extends StatefulWidget {
  final String? userId;

  const ProfileScreen({super.key, this.userId});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final User? currentUser = FirebaseAuth.instance.currentUser!;
  late String _targetUserId;
  late bool _isMyProfile;

  @override
  void initState() {
    super.initState();
    _targetUserId = widget.userId ?? currentUser!.uid;
    _isMyProfile = (_targetUserId == currentUser!.uid);
  }

  Future<void> _sendFriendRequest() async {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    // Kiểm tra xem có lời mời nào đã tồn tại chưa
    final existingRequest1 = await FirebaseFirestore.instance.collection('notifications').where('senderId', isEqualTo: currentUser!.uid).where('receiverId', isEqualTo: _targetUserId).where('type', isEqualTo: 'friend_request').get();
    final existingRequest2 = await FirebaseFirestore.instance.collection('notifications').where('senderId', isEqualTo: _targetUserId).where('receiverId', isEqualTo: currentUser!.uid).where('type', isEqualTo: 'friend_request').get();

    if (existingRequest1.docs.isNotEmpty || existingRequest2.docs.isNotEmpty) {
      scaffoldMessenger.showSnackBar(const SnackBar(content: Text('Bạn đã gửi lời mời hoặc đã nhận được lời mời từ người này.')));
      return;
    }

    try {
      await FirebaseFirestore.instance.collection('notifications').add({
        'type': 'friend_request',
        'senderId': currentUser!.uid,
        'receiverId': _targetUserId,
        'status': 'pending',
        'timestamp': Timestamp.now(),
        'isRead': false,
      });
      scaffoldMessenger.showSnackBar(const SnackBar(content: Text('Đã gửi lời mời kết bạn!')));
    } catch (e) {
      scaffoldMessenger.showSnackBar(SnackBar(content: Text('Gửi lời mời thất bại: $e')));
    }
  }

  Future<void> _startChat() async {
    final navigator = Navigator.of(context);
    // Logic để tìm hoặc tạo cuộc trò chuyện 1-1
    final userDoc = await FirebaseFirestore.instance.collection('users').doc(_targetUserId).get();
    final userName = userDoc.data()?['displayName'] ?? userDoc.data()?['email'] ?? 'Người dùng';

    List<String> ids = [currentUser!.uid, _targetUserId];
    ids.sort();
    String chatId = ids.join('_');

    // --- CHỈ CHUYỂN HƯỚNG, KHÔNG TẠO DOCUMENT RỖNG ---
    // Nếu chat chưa có, ChatScreen sẽ tự xử lý khi gửi tin nhắn đầu tiên
    
    navigator.push(MaterialPageRoute(
      builder: (context) => ChatScreen(
        chatId: chatId, 
        receiverName: userName,
        initialParticipants: ids, // Truyền danh sách thành viên để tạo chat nếu cần
      )
    ));
  }

  // --- CÁC HÀM CHỈNH SỬA HỒ SƠ ĐẦY ĐỦ ---

  Future<void> _showEditOptionsDialog(String currentDisplayName, String currentBio) async {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.person),
              title: const Text('Đổi tên hiển thị'),
              onTap: () {
                Navigator.pop(context);
                _showEditDialog('displayName', currentDisplayName, 'Nhập tên mới');
              },
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Đổi tiểu sử'),
              onTap: () {
                Navigator.pop(context);
                _showEditDialog('bio', currentBio, 'Nhập tiểu sử mới');
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _showEditDialog(String field, String currentValue, String title) async {
    final controller = TextEditingController(text: currentValue);
    final navigator = Navigator.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(hintText: title),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () async {
              final newValue = controller.text.trim();
              if (newValue.isNotEmpty) {
                try {
                  // Cập nhật Firestore
                  await FirebaseFirestore.instance.collection('users').doc(currentUser!.uid).update({
                    field: newValue,
                  });
                  
                  // Nếu đổi tên, reload lại UI bằng setState để người dùng thấy ngay
                  if(mounted) setState(() {});

                  navigator.pop();
                  scaffoldMessenger.showSnackBar(const SnackBar(content: Text('Cập nhật thành công!')));
                } catch (e) {
                  navigator.pop();
                  scaffoldMessenger.showSnackBar(SnackBar(content: Text('Lỗi: $e')));
                }
              }
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  // --- NÚT HÀNH ĐỘNG THÔNG MINH HƠN ---
  Widget _buildActionButton(Map<String, dynamic> userData, String displayName, String bio) {
    if (_isMyProfile) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Expanded(child: ElevatedButton.icon(
            icon: const Icon(Icons.edit_outlined), 
            label: const Text('Chỉnh sửa'), 
            onPressed: () => _showEditOptionsDialog(displayName, bio) // Gọi hàm hiển thị dialog
          )),
          const SizedBox(width: 10),
          Expanded(child: ElevatedButton.icon(
            icon: const Icon(Icons.logout), 
            label: const Text('Đăng xuất'), 
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white), 
            onPressed: () async { 
              await FirebaseAuth.instance.signOut(); 
              if (mounted) Navigator.of(context).popUntil((route) => route.isFirst); 
            }
          )),
        ],
      );
    }

    // Sử dụng StreamBuilder để kiểm tra trạng thái bạn bè và lời mời
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('notifications').where('type', isEqualTo: 'friend_request').snapshots(),
      builder: (context, notificationSnapshot) {
        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(currentUser!.uid).snapshots(),
          builder: (context, userSnapshot) {
            if (!userSnapshot.hasData || !notificationSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final currentUserData = userSnapshot.data!.data() as Map<String, dynamic>;
            final List<dynamic> friendIds = currentUserData['friends'] ?? [];
            final sentRequestIds = notificationSnapshot.data!.docs.where((doc) => doc['senderId'] == currentUser!.uid && doc['receiverId'] == _targetUserId).map((doc) => doc['receiverId']).toList();
            final receivedRequestIds = notificationSnapshot.data!.docs.where((doc) => doc['receiverId'] == currentUser!.uid && doc['senderId'] == _targetUserId).map((doc) => doc['senderId']).toList();

            if (friendIds.contains(_targetUserId)) {
              return ElevatedButton.icon(onPressed: _startChat, icon: const Icon(Icons.chat_bubble_outline), label: const Text('Nhắn tin'));
            } else if (sentRequestIds.contains(_targetUserId) || receivedRequestIds.contains(_targetUserId)) {
              return const ElevatedButton(onPressed: null, child: Text('Chờ xác nhận'));
            } else {
              return ElevatedButton.icon(onPressed: _sendFriendRequest, icon: const Icon(Icons.person_add_alt_1), label: const Text('Thêm bạn bè'));
            }
          }
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isMyProfile ? 'Trang cá nhân' : 'Hồ sơ người dùng')),
      body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: FirebaseFirestore.instance.collection('users').doc(_targetUserId).get(),
        builder: (context, userSnapshot) {
          if (userSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (userSnapshot.hasError || !userSnapshot.data!.exists) {
            return const Center(child: Text('Không thể tải thông tin người dùng.'));
          }

          final userData = userSnapshot.data!.data()!;
          final String displayName = userData['displayName'] ?? 'Chưa có tên';
          final String email = userData['email'] ?? 'Không có email';
          final String bio = userData['bio'] ?? '...';

          return SingleChildScrollView(
            child: Column(
              children: [
                 SizedBox(
                  height: 220,
                  child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                    Positioned(top: 0, left: 0, right: 0, child: Container(height: 160, color: Theme.of(context).colorScheme.surface.withOpacity(0.5))),
                    Positioned(bottom: 0, child: CircleAvatar(radius: 55, backgroundColor: Theme.of(context).scaffoldBackgroundColor, child: CircleAvatar(radius: 50, backgroundColor: Theme.of(context).colorScheme.primary, child: const Icon(Icons.person, size: 60, color: Colors.white)))),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      Text(displayName, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(email, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.grey)),
                      const SizedBox(height: 12),
                      Text(bio, style: Theme.of(context).textTheme.bodyLarge, textAlign: TextAlign.center),
                      const SizedBox(height: 24),
                      _buildActionButton(userData, displayName, bio),
                      const Divider(height: 40, thickness: 1, indent: 20, endIndent: 20),
                      const Align(alignment: Alignment.centerLeft, child: Text('Bài viết', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
                    ],
                  ),
                ),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance.collection('posts').where('userId', isEqualTo: _targetUserId).orderBy('timestamp', descending: true).snapshots(),
                  builder: (context, postSnapshot) {
                    if (postSnapshot.connectionState == ConnectionState.waiting) return const Padding(padding: EdgeInsets.only(top: 20), child: Center(child: CircularProgressIndicator()));
                    if (!postSnapshot.hasData || postSnapshot.data!.docs.isEmpty) return const Padding(padding: EdgeInsets.only(top: 20), child: Text('Chưa có bài đăng nào.'));
                    return ListView.builder(padding: const EdgeInsets.all(0), shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: postSnapshot.data!.docs.length, itemBuilder: (context, index) => PostCard(post: postSnapshot.data!.docs[index]));
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
