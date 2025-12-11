// lib/screens/notifications_screen.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:zalo_app/screens/post_detail_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _currentUser = FirebaseAuth.instance.currentUser;
  
  bool _isSelectionMode = false;
  final Set<String> _selectedNotificationIds = {};
  
  // Khai báo biến Stream để giữ kết nối
  late Stream<QuerySnapshot> _notificationsStream;

  @override
  void initState() {
    super.initState();
    // Khởi tạo Stream MỘT LẦN DUY NHẤT tại đây
    if (_currentUser != null) {
      _notificationsStream = FirebaseFirestore.instance
          .collection('notifications')
          .where('receiverId', isEqualTo: _currentUser!.uid)
          .orderBy('timestamp', descending: true)
          .snapshots();
    }
  }

  // Bật/Tắt chế độ chọn
  void _toggleSelectionMode() {
    setState(() {
      _isSelectionMode = !_isSelectionMode;
      _selectedNotificationIds.clear(); // Xóa các lựa chọn khi thoát chế độ
    });
  }

  // Chọn/Bỏ chọn một thông báo
  void _toggleSelection(String id) {
    setState(() {
      if (_selectedNotificationIds.contains(id)) {
        _selectedNotificationIds.remove(id);
        if (_selectedNotificationIds.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedNotificationIds.add(id);
      }
    });
  }

  // Xóa các thông báo đã chọn
  Future<void> _deleteSelectedNotifications() async {
    if (_selectedNotificationIds.isEmpty) return;

    final count = _selectedNotificationIds.length;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa thông báo'),
        content: Text('Bạn có chắc chắn muốn xóa $count thông báo đã chọn?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm == true) {
      final batch = FirebaseFirestore.instance.batch();
      
      for (final id in _selectedNotificationIds) {
        final docRef = FirebaseFirestore.instance.collection('notifications').doc(id);
        batch.delete(docRef);
      }
      
      await batch.commit();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã xóa $count thông báo')));
        _toggleSelectionMode(); // Thoát chế độ chọn
      }
    }
  }
  
  Future<void> _deleteSingleNotification(String docId) async {
    await FirebaseFirestore.instance.collection('notifications').doc(docId).delete();
  }

  @override
  Widget build(BuildContext context) {
    if (_currentUser == null) {
      return Scaffold(appBar: AppBar(title: const Text('Thông báo')), body: const Center(child: Text('Vui lòng đăng nhập.')));
    }

    return Scaffold(
      appBar: AppBar(
        title: _isSelectionMode 
            ? Text('Đã chọn ${_selectedNotificationIds.length}')
            : const Text('Thông báo'),
        leading: _isSelectionMode 
            ? IconButton(icon: const Icon(Icons.close), onPressed: _toggleSelectionMode)
            : null,
        actions: [
          if (_isSelectionMode)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              onPressed: _deleteSelectedNotifications,
              tooltip: 'Xóa đã chọn',
            )
          else
            IconButton(
              icon: const Icon(Icons.checklist),
              tooltip: 'Chọn nhiều',
              onPressed: _toggleSelectionMode,
            ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _notificationsStream, // Sử dụng biến Stream đã khởi tạo
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('Không có thông báo nào.'));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(8.0),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              final notificationDoc = snapshot.data!.docs[index];
              final notificationData = notificationDoc.data() as Map<String, dynamic>;
              final bool isRead = notificationData['isRead'] ?? false;
              final String docId = notificationDoc.id;
              final bool isSelected = _selectedNotificationIds.contains(docId);

              Widget cardContent = Card(
                margin: const EdgeInsets.only(bottom: 8.0),
                clipBehavior: Clip.antiAlias,
                color: isSelected 
                    ? Theme.of(context).colorScheme.primary.withOpacity(0.3)
                    : (isRead ? Theme.of(context).cardTheme.color : Theme.of(context).colorScheme.primary.withOpacity(0.15)),
                
                shape: isSelected 
                    ? RoundedRectangleBorder(side: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2), borderRadius: BorderRadius.circular(16))
                    : null,

                child: InkWell(
                  onLongPress: () {
                    if (!_isSelectionMode) {
                      _toggleSelectionMode();
                      _toggleSelection(docId);
                    }
                  },
                  onTap: () {
                    if (_isSelectionMode) {
                      _toggleSelection(docId);
                    }
                  },
                  child: NotificationTile(
                    notification: notificationDoc, 
                    isSelectionMode: _isSelectionMode,
                    isSelected: isSelected,
                    onTapOverride: _isSelectionMode ? () => _toggleSelection(docId) : null,
                  ),
                ),
              );

              if (_isSelectionMode) {
                return cardContent;
              }

              return Dismissible(
                key: Key(docId),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20.0),
                  color: Colors.redAccent,
                  child: const Icon(Icons.delete, color: Colors.white),
                ),
                onDismissed: (direction) {
                  _deleteSingleNotification(docId);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Đã xóa thông báo'), duration: Duration(seconds: 1)),
                  );
                },
                child: cardContent,
              );
            },
          );
        },
      ),
    );
  }
}

class NotificationTile extends StatelessWidget {
  final DocumentSnapshot notification;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback? onTapOverride;

  const NotificationTile({
    super.key, 
    required this.notification,
    this.isSelectionMode = false,
    this.isSelected = false,
    this.onTapOverride,
  });

  Future<void> _acceptFriendRequest(BuildContext context) async {
    final currentUser = FirebaseAuth.instance.currentUser!;
    final senderId = notification['senderId'];

    await FirebaseFirestore.instance.collection('users').doc(currentUser.uid).update({'friends': FieldValue.arrayUnion([senderId])});
    await FirebaseFirestore.instance.collection('users').doc(senderId).update({'friends': FieldValue.arrayUnion([currentUser.uid])});
    await notification.reference.delete();
  }

  Future<void> _declineFriendRequest(BuildContext context) async {
    await notification.reference.delete();
  }
  
  Future<void> _markAsRead() async {
    final data = notification.data() as Map<String, dynamic>;
    if (data['isRead'] == false) {
        await notification.reference.update({'isRead': true});
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = notification.data() as Map<String, dynamic>;
    final String type = data['type'] ?? '';
    final bool isRead = data['isRead'] ?? false;

    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('users').doc(data['senderId']).get(),
      builder: (context, userSnapshot) {
        if (!userSnapshot.hasData) {
          return const ListTile(title: Text('Đang tải...'));
        }
        final senderData = userSnapshot.data!.data() as Map<String, dynamic>;
        
        // LOGIC MỚI: DisplayName -> Email -> 'Ai đó'
        String? senderName = senderData['displayName'];
        if (senderName == null || senderName.trim().isEmpty) {
          senderName = senderData['email'];
        }
        final name = senderName ?? 'Ai đó';

        String title;
        Widget? trailing;
        VoidCallback? onTapAction;

        switch (type) {
          case 'friend_request':
            title = '$name đã gửi cho bạn lời mời kết bạn.';
            if (!isSelectionMode) {
              trailing = Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(icon: const Icon(Icons.check, color: Colors.green), onPressed: () => _acceptFriendRequest(context)),
                IconButton(icon: const Icon(Icons.close, color: Colors.red), onPressed: () => _declineFriendRequest(context)),
              ]);
            }
            break;
          case 'like':
            title = '$name đã thích bài viết của bạn.';
            onTapAction = () {
                _markAsRead();
                Navigator.of(context).push(MaterialPageRoute(builder: (context) => PostDetailScreen(postId: data['postId'])));
            };
            break;
          case 'comment':
            title = '$name đã bình luận về bài viết của bạn: "${data['content'] ?? ''}"';
            onTapAction = () {
                _markAsRead();
                Navigator.of(context).push(MaterialPageRoute(builder: (context) => PostDetailScreen(postId: data['postId'])));
            };
            break;
          default:
            title = 'Bạn có thông báo mới.';
            onTapAction = _markAsRead;
        }
        
        final finalOnTap = onTapOverride ?? onTapAction;

        return ListTile(
          leading: isSelectionMode 
            ? Checkbox(value: isSelected, onChanged: (v) => finalOnTap?.call())
            : CircleAvatar(
                backgroundColor: isRead ? Colors.grey : Theme.of(context).colorScheme.primary,
                child: const Icon(Icons.notifications, color: Colors.white),
              ),
          title: Text(
              title, 
              maxLines: 2, 
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontWeight: isRead ? FontWeight.normal : FontWeight.bold
              ),
          ),
          trailing: trailing ?? (isRead || isSelectionMode ? null : const Icon(Icons.circle, size: 10, color: Colors.blueAccent)),
          onTap: finalOnTap,
          contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        );
      },
    );
  }
}
