// lib/screens/create_post_screen.dart

import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class CreatePostScreen extends StatefulWidget {
  final DocumentSnapshot? postToEdit;

  const CreatePostScreen({super.key, this.postToEdit});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _captionController = TextEditingController();
  File? _imageFile;
  String? _existingImageUrl;
  bool _isLoading = false;
  late bool _isEditing;

  @override
  void initState() {
    super.initState();
    _isEditing = widget.postToEdit != null;

    if (_isEditing) {
      final postData = widget.postToEdit!.data() as Map<String, dynamic>;
      _captionController.text = postData['content'] ?? '';
      _existingImageUrl = postData['imageUrl'];
    }

    _captionController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final pickedFile = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
        _existingImageUrl = null;
      });
    }
  }

  Future<void> _submitPost() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    if (_imageFile == null && _existingImageUrl == null && _captionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bài đăng phải có ảnh hoặc nội dung.')));
      return;
    }

    setState(() => _isLoading = true);

    try {
      String? imageUrl = _existingImageUrl;

      if (_imageFile != null) {
        final storageRef = FirebaseStorage.instance.ref().child('post_images').child('${user.uid}_${DateTime.now().toIso8601String()}.jpg');
        await storageRef.putFile(_imageFile!);
        imageUrl = await storageRef.getDownloadURL();
      }

      final postData = {
        'content': _captionController.text.trim(),
        'imageUrl': imageUrl ?? '',
        'timestamp': Timestamp.now(),
      };

      if (_isEditing) {
        await widget.postToEdit!.reference.update(postData);
      } else {
        final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
        final userName = userDoc.data()?['displayName'] ?? userDoc.data()?['email'] ?? 'Ẩn danh';
        await FirebaseFirestore.instance.collection('posts').add({
          ...postData,
          'userId': user.uid,
          'userName': userName,
          'likes': [],
        });
      }

      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đăng bài thất bại: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPost = !_isLoading && (_imageFile != null || (_existingImageUrl != null && _existingImageUrl!.isNotEmpty) || _captionController.text.isNotEmpty);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Chỉnh sửa bài viết' : 'Bài viết mới'),
        centerTitle: false,
        actions: [
          TextButton(
            onPressed: canPost ? _submitPost : null,
            child: _isLoading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_isEditing ? 'LƯU' : 'ĐĂNG', style: TextStyle(color: canPost ? Theme.of(context).colorScheme.primary : Colors.grey)),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          children: [
            // --- Ô NHẬP LIỆU LỚN HƠN ---
            Expanded(
              child: TextField(
                controller: _captionController,
                autofocus: true,
                maxLines: null, // Cho phép không giới hạn số dòng
                expands: true, // Mở rộng để lấp đầy không gian
                textAlignVertical: TextAlignVertical.top,
                decoration: const InputDecoration(
                  hintText: 'Bạn đang nghĩ gì?',
                  border: InputBorder.none,
                ),
              ),
            ),
            const Divider(height: 20),
            // --- KHU VỰC CHỌN ẢNH Ở DƯỚI ---
            Row(
              children: [
                IconButton(
                  onPressed: _pickImage,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  iconSize: 30,
                  tooltip: 'Thêm ảnh',
                ),
                const Spacer(), // Đẩy ảnh preview sang phải
                if (_imageFile != null || (_existingImageUrl != null && _existingImageUrl!.isNotEmpty))
                  SizedBox(
                    width: 80,
                    height: 80,
                    child: Stack(
                      alignment: Alignment.topRight,
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            image: _imageFile != null
                                ? DecorationImage(image: FileImage(_imageFile!), fit: BoxFit.cover)
                                : (_existingImageUrl != null
                                    ? DecorationImage(image: NetworkImage(_existingImageUrl!), fit: BoxFit.cover)
                                    : null),
                          ),
                        ),
                        // Nút xóa ảnh đã chọn
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _imageFile = null;
                              _existingImageUrl = null;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.6),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close, color: Colors.white, size: 16),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
