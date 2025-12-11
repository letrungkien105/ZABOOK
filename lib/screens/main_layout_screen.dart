// lib/screens/main_layout_screen.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:zalo_app/screens/friends_screen.dart';
import 'package:zalo_app/screens/home_screen.dart';
import 'package:zalo_app/screens/profile_screen.dart';
import 'package:zalo_app/screens/chat_list_screen.dart';
import 'package:zalo_app/screens/notifications_screen.dart';

class MainLayoutScreen extends StatefulWidget {
  const MainLayoutScreen({super.key});

  @override
  State<MainLayoutScreen> createState() => _MainLayoutScreenState();
}

class _MainLayoutScreenState extends State<MainLayoutScreen> {
  int _selectedIndex = 0;
  final _currentUser = FirebaseAuth.instance.currentUser;

  static const List<Widget> _widgetOptions = <Widget>[
    HomeScreen(),
    ChatListScreen(),
    FriendsScreen(), 
    NotificationsScreen(),
    ProfileScreen(),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: _widgetOptions,
      ),
      // --- LỒNG 2 STREAMBUILDER ĐỂ THEO DÕI CẢ THÔNG BÁO VÀ TIN NHẮN ---
      bottomNavigationBar: StreamBuilder<QuerySnapshot>(
        stream: _currentUser != null
            ? FirebaseFirestore.instance.collection('notifications').where('receiverId', isEqualTo: _currentUser!.uid).where('isRead', isEqualTo: false).snapshots()
            : null,
        builder: (context, notificationSnapshot) {
          final hasUnreadNotifications = notificationSnapshot.hasData && notificationSnapshot.data!.docs.isNotEmpty;

          return StreamBuilder<QuerySnapshot>(
            stream: _currentUser != null
                ? FirebaseFirestore.instance.collection('chats').where('participants', arrayContains: _currentUser!.uid).snapshots()
                : null,
            builder: (context, chatSnapshot) {
              bool hasUnreadMessages = false;
              if (chatSnapshot.hasData) {
                for (var doc in chatSnapshot.data!.docs) {
                  final data = doc.data() as Map<String, dynamic>;
                  final lastMessageTimestamp = data['lastMessageTimestamp'] as Timestamp?;
                  final lastReadData = data['lastRead'] as Map<String, dynamic>?;
                  final myLastReadTimestamp = lastReadData?[_currentUser!.uid] as Timestamp?;

                  if (lastMessageTimestamp != null) {
                    if (myLastReadTimestamp == null) {
                       if (data['lastMessage'] != null && (data['lastMessage'] as String).isNotEmpty) {
                          hasUnreadMessages = true;
                          break; 
                       }
                    } else if (lastMessageTimestamp.compareTo(myLastReadTimestamp) > 0) {
                      hasUnreadMessages = true;
                      break;
                    }
                  }
                }
              }

              return NavigationBar(
                height: 70,
                selectedIndex: _selectedIndex,
                onDestinationSelected: _onItemTapped,
                backgroundColor: theme.navigationBarTheme.backgroundColor,
                indicatorColor: theme.navigationBarTheme.indicatorColor,
                destinations: <Widget>[
                  const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Bảng tin'),
                  
                  // --- THÊM BADGE CHO TIN NHẮN ---
                  NavigationDestination(
                    icon: Badge(isLabelVisible: hasUnreadMessages, child: const Icon(Icons.chat_outlined)),
                    selectedIcon: Badge(isLabelVisible: hasUnreadMessages, child: const Icon(Icons.chat)),
                    label: 'Nhắn tin',
                  ),
                  
                  const NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'Bạn bè'),
                  
                  NavigationDestination(
                    icon: Badge(isLabelVisible: hasUnreadNotifications, child: const Icon(Icons.notifications_outlined)),
                    selectedIcon: Badge(isLabelVisible: hasUnreadNotifications, child: const Icon(Icons.notifications)),
                    label: 'Thông báo',
                  ),
                  const NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Cá nhân'),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
