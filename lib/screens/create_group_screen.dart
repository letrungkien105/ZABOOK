// lib/screens/create_group_screen.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final _groupNameController = TextEditingController();
  final _currentUser = FirebaseAuth.instance.currentUser!;
  final Set<String> _selectedUserIds = {};
  bool _isLoading = false;

  @override
  void dispose() {
    _groupNameController.dispose();
    super.dispose();
  }

  Future<void> _createGroup() async {
    if (_groupNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập tên nhóm')),
      );
      return;
    }

    if (_selectedUserIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn ít nhất 1 thành viên')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final participants = [_currentUser.uid, ..._selectedUserIds];
      
      // Tạo document mới trong collection 'chats'
      await FirebaseFirestore.instance.collection('chats').add({
        'groupName': _groupNameController.text.trim(),
        'participants': participants,
        'adminId': _currentUser.uid,
        'lastMessage': 'Nhóm "${_groupNameController.text.trim()}" đã được tạo',
        'lastMessageTimestamp': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'type': 'group', // Đánh dấu là nhóm chat
      });

      if (mounted) {
        Navigator.of(context).pop(); // Quay lại màn hình danh sách chat
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi khi tạo nhóm: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tạo nhóm mới'),
        actions: [
          TextButton(
            onPressed: _isLoading ? null : _createGroup,
            child: const Text('Tạo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: Column(
        children: [
          // Phần nhập tên nhóm
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _groupNameController,
              decoration: const InputDecoration(
                labelText: 'Tên nhóm',
                prefixIcon: Icon(Icons.group),
                hintText: 'Nhập tên nhóm...',
              ),
            ),
          ),
          
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Chọn thành viên:',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
          ),

          // Danh sách bạn bè để chọn
          Expanded(
            child: StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(_currentUser.uid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('Đã xảy ra lỗi'));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final userData = snapshot.data!.data() as Map<String, dynamic>?;
                final List<dynamic> friendIds = userData?['friends'] ?? [];

                if (friendIds.isEmpty) {
                  return const Center(
                    child: Text('Bạn chưa có bạn bè nào để thêm vào nhóm.'),
                  );
                }

                // Lấy thông tin chi tiết của các bạn bè
                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('users')
                      .where(FieldPath.documentId, whereIn: friendIds)
                      .snapshots(),
                  builder: (context, friendsSnapshot) {
                    if (friendsSnapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    
                    if (!friendsSnapshot.hasData || friendsSnapshot.data!.docs.isEmpty) {
                      return const Center(child: Text('Không tìm thấy thông tin bạn bè.'));
                    }

                    return ListView.builder(
                      itemCount: friendsSnapshot.data!.docs.length,
                      itemBuilder: (context, index) {
                        final friendDoc = friendsSnapshot.data!.docs[index];
                        final friendData = friendDoc.data() as Map<String, dynamic>;
                        final friendId = friendDoc.id;
                        final friendName = friendData['displayName'] ?? friendData['email'] ?? 'Không tên';
                        final isSelected = _selectedUserIds.contains(friendId);

                        return CheckboxListTile(
                          value: isSelected,
                          onChanged: (bool? value) {
                            setState(() {
                              if (value == true) {
                                _selectedUserIds.add(friendId);
                              } else {
                                _selectedUserIds.remove(friendId);
                              }
                            });
                          },
                          secondary: const CircleAvatar(child: Icon(Icons.person)),
                          title: Text(friendName),
                          subtitle: Text(friendData['email'] ?? ''),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
