// lib/screens/group_settings_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class GroupSettingsScreen extends StatefulWidget {
  final String chatId;
  final String groupName;

  const GroupSettingsScreen({super.key, required this.chatId, required this.groupName});

  @override
  State<GroupSettingsScreen> createState() => _GroupSettingsScreenState();
}

class _GroupSettingsScreenState extends State<GroupSettingsScreen> {
  final _currentUser = FirebaseAuth.instance.currentUser!;
  bool _isAdmin = false;
  String? _adminId;

  @override
  void initState() {
    super.initState();
    _checkAdminRole();
  }

  Future<void> _checkAdminRole() async {
    final chatDoc = await FirebaseFirestore.instance.collection('chats').doc(widget.chatId).get();
    if (chatDoc.exists) {
      final data = chatDoc.data() as Map<String, dynamic>;
      setState(() {
        _adminId = data['adminId'];
        _isAdmin = _adminId == _currentUser.uid;
      });
    }
  }
  
  Future<void> _sendSystemMessage(String content) async {
    await FirebaseFirestore.instance.collection('chats').doc(widget.chatId).collection('messages').add({
      'senderId': 'system',
      'content': content,
      'timestamp': Timestamp.now(),
      'isSystem': true,
    });
    
    // Cập nhật lastMessage để hiển thị bên ngoài danh sách chat
    await FirebaseFirestore.instance.collection('chats').doc(widget.chatId).update({
        'lastMessage': content,
        'lastMessageTimestamp': Timestamp.now(),
    });
  }

  // --- HÀM ĐỔI TÊN NHÓM (MỚI) ---
  Future<void> _renameGroup(String currentName) async {
    final controller = TextEditingController(text: currentName);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Đổi tên nhóm'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'Nhập tên nhóm mới'),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Lưu')),
        ],
      ),
    );

    if (confirm == true) {
      final newName = controller.text.trim();
      if (newName.isNotEmpty && newName != currentName) {
        try {
          await FirebaseFirestore.instance.collection('chats').doc(widget.chatId).update({
            'groupName': newName,
          });
          
          // Lấy tên người thực hiện để thông báo
          final currentUserDoc = await FirebaseFirestore.instance.collection('users').doc(_currentUser.uid).get();
          final userData = currentUserDoc.data();
          String currentUserName = 'Quản trị viên';
          
          if (userData != null) {
             // Logic ưu tiên tên hiển thị -> Email
             final String? displayName = userData['displayName'];
             final String? email = userData['email'];
             if (displayName != null && displayName.trim().isNotEmpty) {
               currentUserName = displayName;
             } else {
               currentUserName = email ?? 'Quản trị viên';
             }
          }
          
          await _sendSystemMessage('$currentUserName đã đổi tên nhóm thành "$newName"');
          
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đổi tên nhóm thành công')));
        } catch (e) {
           if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
        }
      }
    }
  }

  Future<void> _removeMember(String userId, String userName) async {
    if (!_isAdmin) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa thành viên'),
        content: Text('Bạn có chắc chắn muốn xóa $userName khỏi nhóm?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await FirebaseFirestore.instance.collection('chats').doc(widget.chatId).update({
          'participants': FieldValue.arrayRemove([userId])
        });
        
        // Gửi thông báo hệ thống
        final currentUserDoc = await FirebaseFirestore.instance.collection('users').doc(_currentUser.uid).get();
        final userData = currentUserDoc.data();
        String currentUserName = 'Quản trị viên';
          
        if (userData != null) {
             final String? displayName = userData['displayName'];
             final String? email = userData['email'];
             if (displayName != null && displayName.trim().isNotEmpty) {
               currentUserName = displayName;
             } else {
               currentUserName = email ?? 'Quản trị viên';
             }
        }
        await _sendSystemMessage('$currentUserName đã xóa $userName khỏi nhóm');

        if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã xóa $userName khỏi nhóm')));
      } catch (e) {
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
      }
    }
  }

  Future<void> _leaveGroup() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rời nhóm'),
        content: const Text('Bạn có chắc chắn muốn rời khỏi nhóm này?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Rời nhóm', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await FirebaseFirestore.instance.collection('chats').doc(widget.chatId).update({
          'participants': FieldValue.arrayRemove([_currentUser.uid])
        });

        // Gửi thông báo hệ thống
        final currentUserDoc = await FirebaseFirestore.instance.collection('users').doc(_currentUser.uid).get();
        final userData = currentUserDoc.data();
        String currentUserName = 'Thành viên';
          
        if (userData != null) {
             final String? displayName = userData['displayName'];
             final String? email = userData['email'];
             if (displayName != null && displayName.trim().isNotEmpty) {
               currentUserName = displayName;
             } else {
               currentUserName = email ?? 'Thành viên';
             }
        }
        await _sendSystemMessage('$currentUserName đã rời khỏi nhóm');

        if(mounted) Navigator.popUntil(context, (route) => route.isFirst);
      } catch (e) {
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
      }
    }
  }
  
  void _showAddMemberDialog(List<dynamic> currentParticipants) {
    showDialog(
      context: context,
      builder: (context) => AddMemberDialog(chatId: widget.chatId, currentParticipants: currentParticipants, parent: this),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thông tin nhóm'),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('chats').doc(widget.chatId).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          if (!snapshot.data!.exists) return const Center(child: Text('Nhóm không tồn tại hoặc đã bị xóa.'));
          
          final chatData = snapshot.data!.data() as Map<String, dynamic>;
          final List<dynamic> participants = chatData['participants'] ?? [];
          final adminId = chatData['adminId'];
          // Lấy tên nhóm Realtime
          final groupName = chatData['groupName'] ?? widget.groupName;

          return Column(
            children: [
              ListTile(
                leading: const CircleAvatar(radius: 30, child: Icon(Icons.groups, size: 30)),
                // Hiển thị tên nhóm cùng nút edit nếu là Admin
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        groupName, 
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      )
                    ),
                    if (_isAdmin)
                      IconButton(
                        icon: const Icon(Icons.edit, size: 20),
                        onPressed: () => _renameGroup(groupName),
                        tooltip: 'Đổi tên nhóm',
                      )
                  ],
                ),
                subtitle: Text('${participants.length} thành viên'),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.person_add),
                title: const Text('Thêm thành viên'),
                onTap: () => _showAddMemberDialog(participants),
              ),
              const Divider(),
              Expanded(
                child: ListView.builder(
                  itemCount: participants.length,
                  itemBuilder: (context, index) {
                    final userId = participants[index];
                    return FutureBuilder<DocumentSnapshot>(
                      future: FirebaseFirestore.instance.collection('users').doc(userId).get(),
                      builder: (context, userSnapshot) {
                        if (!userSnapshot.hasData) return const SizedBox();
                        final userData = userSnapshot.data!.data() as Map<String, dynamic>;
                        
                        // Logic hiển thị tên thành viên: DisplayName -> Email
                        String memberName = 'Thành viên';
                        if (userData != null) {
                           final String? name = userData['displayName'];
                           final String? email = userData['email'];
                           if (name != null && name.trim().isNotEmpty) {
                             memberName = name;
                           } else {
                             memberName = email ?? 'Thành viên';
                           }
                        }
                        
                        final isMe = userId == _currentUser.uid;
                        final isUserAdmin = userId == adminId;

                        return ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.person)),
                          title: Text(memberName + (isMe ? ' (Bạn)' : '')),
                          subtitle: isUserAdmin ? const Text('Quản trị viên', style: TextStyle(color: Colors.blue)) : null,
                          trailing: (_isAdmin && !isMe) 
                              ? IconButton(
                                  icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                                  onPressed: () => _removeMember(userId, memberName),
                                ) 
                              : null,
                        );
                      },
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: ElevatedButton.icon(
                  onPressed: _leaveGroup,
                  icon: const Icon(Icons.exit_to_app),
                  label: const Text('Rời nhóm'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class AddMemberDialog extends StatefulWidget {
  final String chatId;
  final List<dynamic> currentParticipants;
  final _GroupSettingsScreenState parent; // Để gọi hàm gửi tin nhắn hệ thống

  const AddMemberDialog({super.key, required this.chatId, required this.currentParticipants, required this.parent});

  @override
  State<AddMemberDialog> createState() => _AddMemberDialogState();
}

class _AddMemberDialogState extends State<AddMemberDialog> {
  final _currentUser = FirebaseAuth.instance.currentUser!;
  final Set<String> _selectedUserIds = {};
  final Map<String, String> _selectedUserNames = {}; // Lưu tên để thông báo

  Future<void> _addSelectedMembers() async {
    if (_selectedUserIds.isEmpty) return;
    
    try {
      await FirebaseFirestore.instance.collection('chats').doc(widget.chatId).update({
        'participants': FieldValue.arrayUnion(_selectedUserIds.toList())
      });
      
      // Gửi thông báo hệ thống
      final currentUserDoc = await FirebaseFirestore.instance.collection('users').doc(_currentUser.uid).get();
      final userData = currentUserDoc.data();
      String currentUserName = 'Thành viên';
      if (userData != null) {
           final String? displayName = userData['displayName'];
           final String? email = userData['email'];
           if (displayName != null && displayName.trim().isNotEmpty) {
             currentUserName = displayName;
           } else {
             currentUserName = email ?? 'Thành viên';
           }
      }
      
      // Tạo chuỗi tên các thành viên mới
      final newMembersNames = _selectedUserNames.values.join(', ');
      await widget.parent._sendSystemMessage('$currentUserName đã thêm $newMembersNames vào nhóm');

      if(mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã thêm thành viên mới')));
      }
    } catch (e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Thêm thành viên'),
      content: SizedBox(
        width: double.maxFinite,
        height: 300,
        child: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(_currentUser.uid).snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            
            final userData = snapshot.data!.data() as Map<String, dynamic>;
            final List<dynamic> friendIds = userData['friends'] ?? [];
            
            // Lọc ra những người bạn chưa có trong nhóm
            final availableFriends = friendIds.where((id) => !widget.currentParticipants.contains(id)).toList();

            if (availableFriends.isEmpty) {
              return const Center(child: Text('Không có bạn bè nào để thêm.'));
            }

            return ListView.builder(
              itemCount: availableFriends.length,
              itemBuilder: (context, index) {
                final friendId = availableFriends[index];
                return FutureBuilder<DocumentSnapshot>(
                  future: FirebaseFirestore.instance.collection('users').doc(friendId).get(),
                  builder: (context, friendSnapshot) {
                    if (!friendSnapshot.hasData) return const SizedBox();
                    final friendData = friendSnapshot.data!.data() as Map<String, dynamic>;
                    
                    // Logic hiển thị tên bạn bè: DisplayName -> Email
                    String friendName = 'Bạn bè';
                    final String? name = friendData['displayName'];
                    final String? email = friendData['email'];
                    if (name != null && name.trim().isNotEmpty) {
                      friendName = name;
                    } else {
                      friendName = email ?? 'Bạn bè';
                    }
                    
                    return CheckboxListTile(
                      title: Text(friendName),
                      value: _selectedUserIds.contains(friendId),
                      onChanged: (val) {
                        setState(() {
                          if (val == true) {
                            _selectedUserIds.add(friendId);
                            _selectedUserNames[friendId] = friendName;
                          } else {
                            _selectedUserIds.remove(friendId);
                            _selectedUserNames.remove(friendId);
                          }
                        });
                      },
                    );
                  },
                );
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
        TextButton(onPressed: _addSelectedMembers, child: const Text('Thêm')),
      ],
    );
  }
}
