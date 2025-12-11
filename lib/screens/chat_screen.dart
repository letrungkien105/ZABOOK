// lib/screens/chat_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart'; // Thêm import intl
import 'package:zalo_app/screens/group_settings_screen.dart';
import 'package:zalo_app/widgets/chat_bubble.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String receiverName;
  final List<String>? initialParticipants;

  const ChatScreen({
    super.key, 
    required this.chatId, 
    required this.receiverName,
    this.initialParticipants,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();
  final _currentUser = FirebaseAuth.instance.currentUser!;
  Timestamp? _myClearedAt; 

  void _markAsRead() {
    FirebaseFirestore.instance.collection('chats').doc(widget.chatId).update({
      'lastRead.${_currentUser.uid}': Timestamp.now(),
    }).catchError((e) {
    });
  }

  @override
  void initState() {
    super.initState();
    _markAsRead();
    _getClearedAtTimestamp();
  }
  
  void _getClearedAtTimestamp() async {
    try {
      final doc = await FirebaseFirestore.instance.collection('chats').doc(widget.chatId).get();
      if (doc.exists) {
         final data = doc.data() as Map<String, dynamic>;
         final clearedData = data['chat_cleared_at'] as Map<String, dynamic>?;
         if (clearedData != null && clearedData.containsKey(_currentUser.uid)) {
           if(mounted) {
             setState(() {
               _myClearedAt = clearedData[_currentUser.uid] as Timestamp;
             });
           }
         }
      }
    } catch (e) {
    }
  }

  void _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;
    final messageContent = _messageController.text.trim();
    _messageController.clear();

    try {
      await FirebaseFirestore.instance.collection('chats').doc(widget.chatId).collection('messages').add({
        'senderId': _currentUser.uid,
        'content': messageContent,
        'timestamp': Timestamp.now(),
        'isSystem': false,
      });

      final Map<String, dynamic> chatData = {
        'lastMessage': messageContent,
        'lastMessageTimestamp': Timestamp.now(),
        'lastRead': {
           _currentUser.uid: Timestamp.now()
        },
      };

      if (widget.initialParticipants != null) {
        chatData['participants'] = widget.initialParticipants;
      }

      await FirebaseFirestore.instance.collection('chats').doc(widget.chatId).set(
        chatData, 
        SetOptions(merge: true) 
      );
      
    } catch (e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gửi tin nhắn thất bại: $e')));
    }
  }

  Future<void> _deleteChat() async {
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa cuộc trò chuyện?'),
        content: const Text('Cuộc trò chuyện sẽ bị ẩn khỏi danh sách của bạn.\nTin nhắn cũ sẽ không còn hiển thị với bạn, nhưng vẫn hiển thị với người kia.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Xóa', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirmed ?? false) {
      try {
        await FirebaseFirestore.instance.collection('chats').doc(widget.chatId).set({
          'chat_cleared_at': {
             _currentUser.uid: Timestamp.now()
          }
        }, SetOptions(merge: true));

        if (navigator.canPop()) {
          navigator.pop();
        }
      } catch (e) {
         if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Xóa thất bại: $e')));
      }
    }
  }

  void _openGroupSettings() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (context) => GroupSettingsScreen(
        chatId: widget.chatId,
        groupName: widget.receiverName,
      ),
    ));
  }
  
  // --- LOGIC FORMAT NGÀY ---
  String _formatDateSeparator(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final messageDate = DateTime(date.year, date.month, date.day);

    if (messageDate == today) {
      return 'Hôm nay';
    } else if (messageDate == yesterday) {
      return 'Hôm qua';
    } else {
      return DateFormat('dd/MM/yyyy').format(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.receiverName),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: _openGroupSettings,
            tooltip: 'Thông tin & Cài đặt',
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent), 
            onPressed: _deleteChat, 
            tooltip: 'Xóa cuộc trò chuyện'
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('chats').doc(widget.chatId).collection('messages').orderBy('timestamp', descending: true).snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text('Hãy bắt đầu cuộc trò chuyện!'));
                }
                
                _markAsRead();

                return ListView.builder(
                  reverse: true,
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    final messageDoc = snapshot.data!.docs[index];
                    final messageData = messageDoc.data() as Map<String, dynamic>;
                    
                    // --- LOGIC LỌC TIN NHẮN CŨ ---
                    if (_myClearedAt != null) {
                       final msgTime = messageData['timestamp'] as Timestamp?;
                       if (msgTime != null && msgTime.compareTo(_myClearedAt!) <= 0) {
                         return const SizedBox.shrink();
                       }
                    }

                    final bool isMe = messageData['senderId'] == _currentUser.uid;
                    final bool isSystem = messageData['isSystem'] == true;
                    final Timestamp? timestamp = messageData['timestamp'];

                    // --- LOGIC HIỂN THỊ NGÀY (DATE SEPARATOR) ---
                    bool showDateSeparator = false;
                    String dateSeparatorText = '';

                    if (timestamp != null) {
                      // Nếu là phần tử cuối cùng (tức là tin nhắn đầu tiên của cuộc trò chuyện) -> Luôn hiện ngày
                      if (index == snapshot.data!.docs.length - 1) {
                        showDateSeparator = true;
                        dateSeparatorText = _formatDateSeparator(timestamp.toDate());
                      } else {
                        // So sánh với tin nhắn LIỀN TRƯỚC (tức index + 1 vì list đảo ngược)
                        final prevMessageDoc = snapshot.data!.docs[index + 1];
                        final prevMessageData = prevMessageDoc.data() as Map<String, dynamic>;
                        final Timestamp? prevTimestamp = prevMessageData['timestamp'];

                        if (prevTimestamp != null) {
                          final date = timestamp.toDate();
                          final prevDate = prevTimestamp.toDate();
                          
                          // Nếu khác ngày -> Hiện separator
                          if (date.year != prevDate.year || date.month != prevDate.month || date.day != prevDate.day) {
                             showDateSeparator = true;
                             dateSeparatorText = _formatDateSeparator(date);
                          }
                        }
                      }
                    }

                    return Column(
                      children: [
                        // Vì reverse = true, nên phần tử "trên cùng" (cũ hơn) lại nằm ở dưới trong code Column này
                        // Nhưng ListView đảo ngược nên thứ tự hiển thị trên màn hình là:
                        // [Date Separator] (Trên)
                        // [Chat Bubble] (Dưới)
                        // Nên trong Column ta đặt DateSeparator Ở CUỐI (vì nó sẽ hiển thị ở trên ChatBubble trong màn hình đảo ngược)
                        // KHOAN! Column không bị đảo ngược, chỉ có ListView bị đảo.
                        // Trong ListView reverse:
                        // Item 0 (Mới nhất - Đáy màn hình)
                        // Item 1 ...
                        // Item N (Cũ nhất - Đỉnh màn hình)
                        
                        // Nếu ta muốn Date Separator nằm TRÊN tin nhắn, trong ListView reverse, "TRÊN" nghĩa là "SAU" tin nhắn đó trong danh sách render?
                        // Không, "Trên" về mặt vị trí y.
                        // Trong Column: [Widget A, Widget B]. Widget A ở trên, Widget B ở dưới.
                        // Dù ListView reverse hay không, Column vẫn render A trên B.
                        // Vấn đề là ListView reverse xếp các Item từ dưới lên trên.
                        // Item(index) -> nằm dưới Item(index+1).
                        
                        // Vậy nếu ta muốn:
                        // [Ngày 20/10]
                        // [Tin nhắn A]
                        
                        // Thì Item chứa Tin nhắn A phải render cả cái Header đó.
                        // Trong ListView reverse, Item này nằm ở vị trí X.
                        // Column: [Header, Bubble].
                        // Hiển thị: 
                        // Header
                        // Bubble
                        // (Item tiếp theo ở dưới nó nếu reverse=false, hoặc ở trên nó nếu reverse=true???)
                        
                        // ListView(reverse: true):
                        // Đáy màn hình
                        // Item 0
                        // Item 1
                        // ...
                        // Item N
                        // Đỉnh màn hình
                        
                        // Vậy Item N (cũ nhất) nằm trên cùng.
                        // Nếu Item N có Header "Hôm nay", thì Column của Item N là:
                        // [Header]
                        // [Bubble]
                        // -> Header nằm trên Bubble -> ĐÚNG.
                        
                        if (showDateSeparator) 
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16.0),
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.5),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  dateSeparatorText,
                                  style: TextStyle(fontSize: 12, color: Theme.of(context).textTheme.bodySmall?.color),
                                ),
                              ),
                            ),
                          ),

                        ChatBubble(
                          message: messageData['content'] ?? '', 
                          isMe: isMe,
                          isSystem: isSystem,
                          senderId: isMe ? null : messageData['senderId'],
                          timestamp: timestamp, // Truyền timestamp vào bubble
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(children: [ Expanded(child: TextField(controller: _messageController, decoration: const InputDecoration(hintText: 'Nhập tin nhắn...'), onSubmitted: (_) => _sendMessage())), IconButton(icon: const Icon(Icons.send), onPressed: _sendMessage) ],),
          ),
        ],
      ),
    );
  }
}
