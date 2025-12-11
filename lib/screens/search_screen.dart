// lib/screens/search_screen.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:zalo_app/screens/profile_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _searchController = TextEditingController();
  final _currentUser = FirebaseAuth.instance.currentUser!;
  Stream<QuerySnapshot>? _usersStream;
  String _searchText = "";

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _searchText = _searchController.text;
        _updateSearchStream();
      });
    });
  }

  void _updateSearchStream() {
    if (_searchText.isNotEmpty) {
      String lowerCaseSearchText = _searchText.toLowerCase();
      _usersStream = FirebaseFirestore.instance
          .collection('users')
          .where('email', isGreaterThanOrEqualTo: lowerCaseSearchText)
          .where('email', isLessThanOrEqualTo: '$lowerCaseSearchText\uf8ff')
          .snapshots();
    } else {
      _usersStream = null;
    }
  }

  // --- HÀM GỬI LỜI MỜI KẾT BẠN ---
  Future<void> _sendFriendRequest(String receiverId) async {
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    // 1. Kiểm tra xem có gửi trùng lặp không (từ cả 2 phía)
    final existingRequest1 = await FirebaseFirestore.instance.collection('notifications').where('senderId', isEqualTo: _currentUser.uid).where('receiverId', isEqualTo: receiverId).where('type', isEqualTo: 'friend_request').get();
    final existingRequest2 = await FirebaseFirestore.instance.collection('notifications').where('senderId', isEqualTo: receiverId).where('receiverId', isEqualTo: _currentUser.uid).where('type', isEqualTo: 'friend_request').get();

    if (existingRequest1.docs.isNotEmpty || existingRequest2.docs.isNotEmpty) {
      scaffoldMessenger.showSnackBar(const SnackBar(content: Text('Bạn đã gửi lời mời hoặc đã nhận được lời mời từ người này.')));
      return;
    }

    // 2. Tạo thông báo lời mời kết bạn
    try {
      await FirebaseFirestore.instance.collection('notifications').add({
        'type': 'friend_request',
        'senderId': _currentUser.uid,
        'receiverId': receiverId,
        'status': 'pending',
        'timestamp': Timestamp.now(),
        'isRead': false, // Thêm trạng thái chưa đọc
      });
      scaffoldMessenger.showSnackBar(const SnackBar(content: Text('Đã gửi lời mời kết bạn!')));
    } catch (e) {
      scaffoldMessenger.showSnackBar(SnackBar(content: Text('Gửi lời mời thất bại: $e')));
    }
  }


  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tìm kiếm bạn bè'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Tìm kiếm theo email...',
                suffixIcon: _searchText.isNotEmpty ? IconButton(icon: const Icon(Icons.clear), onPressed: _searchController.clear) : const Icon(Icons.search),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _usersStream,
              builder: (context, snapshot) {
                if (_searchText.isEmpty) {
                  return const Center(child: Text('Nhập email để tìm kiếm bạn bè.'));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return const Center(child: Text('Đã xảy ra lỗi!'));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text('Không tìm thấy người dùng nào.'));
                }

                return ListView(children: snapshot.data!.docs.map((doc) {
                  final userData = doc.data() as Map<String, dynamic>;
                  if (doc.id == _currentUser.uid) {
                    return const SizedBox.shrink();
                  }
                  return ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.person)),
                    title: Text(userData['displayName'] ?? userData['email']),
                    subtitle: Text(userData['email']),
                    // --- THÊM NÚT KẾT BẠN ---
                    trailing: IconButton(
                      icon: const Icon(Icons.person_add_alt_1_outlined),
                      onPressed: () => _sendFriendRequest(doc.id),
                    ),
                    onTap: () {
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (context) => ProfileScreen(userId: doc.id),
                      ));
                    },
                  );
                }).toList());
              },
            ),
          ),
        ],
      ),
    );
  }
}
