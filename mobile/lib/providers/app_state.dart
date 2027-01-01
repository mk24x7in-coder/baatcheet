import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models.dart';
import '../services/api_service.dart';

class AppState extends ChangeNotifier {
  final ApiService api = ApiService();

  bool initialized = false;
  bool isLoading = false;
  String? errorMessage;

  UserModel? currentUser;
  String? token;
  String serverUrl = ApiService.defaultBaseUrl;

  String selectedLanguage = 'all';
  String selectedTopic = 'All';
  String feedMode = 'trending'; // trending | following

  List<PostModel> posts = [];
  List<RoomSummary> rooms = [];
  List<GiftModel> gifts = [];
  List<WalletTransaction> transactions = [];
  bool canClaimDaily = false;
  int dailyBonusAmount = 100;

  bool get isAuthenticated => currentUser != null && token != null;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString('server_url');
    if (savedUrl == null || savedUrl.isEmpty || savedUrl.contains('10.0.2.2')) {
      serverUrl = ApiService.defaultBaseUrl;
      await prefs.setString('server_url', serverUrl);
    } else {
      serverUrl = savedUrl;
    }
    token = prefs.getString('auth_token');
    selectedLanguage = prefs.getString('selected_lang') ?? 'all';
    api.baseUrl = serverUrl;
    api.token = token;

    if (token != null && token!.isNotEmpty) {
      try {
        final data = await api.get('/api/auth/me');
        currentUser = UserModel.fromJson(data['user'] as Map<String, dynamic>);
        await Future.wait([loadFeed(), loadRooms(), loadGifts(), loadWallet()]);
      } catch (_) {
        // Token expired or server changed
        token = null;
        currentUser = null;
        api.token = null;
      }
    }
    initialized = true;
    notifyListeners();
  }

  Future<void> setServerUrl(String url) async {
    final clean = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (clean.isEmpty) return;
    serverUrl = clean;
    api.baseUrl = clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('server_url', clean);
    notifyListeners();
  }

  Future<void> setLanguage(String code) async {
    selectedLanguage = code;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_lang', code);
    notifyListeners();
    if (isAuthenticated) {
      await Future.wait([loadFeed(), loadRooms()]);
    }
  }

  Future<void> setTopic(String topic) async {
    selectedTopic = topic;
    notifyListeners();
    if (isAuthenticated) {
      await Future.wait([loadFeed(), loadRooms()]);
    }
  }

  Future<void> setFeedMode(String mode) async {
    feedMode = mode;
    notifyListeners();
    if (isAuthenticated) {
      await loadFeed();
    }
  }

  Future<void> _saveSession(Map<String, dynamic> data) async {
    token = data['token'] as String;
    currentUser = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    api.token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token!);
    await Future.wait([loadFeed(), loadRooms(), loadGifts(), loadWallet()]);
  }

  Future<void> login(String username, String password) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final data = await api.post('/api/auth/login', body: {'username': username, 'password': password});
      await _saveSession(data);
    } catch (e) {
      errorMessage = e.toString();
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> register({
    required String username,
    required String displayName,
    required String password,
    required String language,
    String? phone,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final data = await api.post('/api/auth/register', body: {
        'username': username,
        'displayName': displayName,
        'password': password,
        'language': language,
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      });
      await _saveSession(data);
    } catch (e) {
      errorMessage = e.toString();
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> demoLogin({String username = 'aarav_shayari'}) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final data = await api.post('/api/auth/demo', body: {'username': username});
      await _saveSession(data);
    } catch (e) {
      errorMessage = e.toString();
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    token = null;
    currentUser = null;
    api.token = null;
    posts = [];
    rooms = [];
    transactions = [];
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    notifyListeners();
  }

  Future<void> refreshMe() async {
    if (!isAuthenticated) return;
    try {
      final data = await api.get('/api/auth/me');
      currentUser = UserModel.fromJson(data['user'] as Map<String, dynamic>);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> updateProfile({String? displayName, String? bio, String? language}) async {
    final data = await api.patch('/api/users/me', body: {
      'displayName': ?displayName,
      'bio': ?bio,
      'language': ?language,
    });
    currentUser = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    notifyListeners();
  }

  // ---- Social Feed ----
  Future<void> loadFeed() async {
    try {
      final data = await api.get('/api/posts', query: {
        'language': selectedLanguage,
        'topic': selectedTopic,
        'mode': feedMode,
      });
      posts = (data['posts'] as List)
          .map((e) => PostModel.fromJson(e as Map<String, dynamic>))
          .toList();
      notifyListeners();
    } catch (e) {
      errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<PostModel> createPost({
    required String content,
    required String topic,
    required String language,
    required String themeKey,
  }) async {
    final data = await api.post('/api/posts', body: {
      'content': content,
      'topic': topic,
      'language': language,
      'themeKey': themeKey,
    });
    final created = PostModel.fromJson(data['post'] as Map<String, dynamic>);
    posts = [created, ...posts];
    notifyListeners();
    return created;
  }

  Future<void> toggleLike(PostModel post) async {
    final idx = posts.indexWhere((p) => p.id == post.id);
    if (idx != -1) {
      posts[idx] = post.copyWith(
        isLiked: !post.isLiked,
        likesCount: post.isLiked ? (post.likesCount - 1).clamp(0, 999999) : post.likesCount + 1,
      );
      notifyListeners();
    }
    try {
      final data = await api.post('/api/posts/${post.id}/like');
      final i = posts.indexWhere((p) => p.id == post.id);
      if (i != -1) {
        posts[i] = posts[i].copyWith(
          isLiked: data['isLiked'] == true,
          likesCount: data['likesCount'] as int,
        );
        notifyListeners();
      }
    } catch (_) {
      await loadFeed();
    }
  }

  Future<void> recordShare(PostModel post) async {
    try {
      final data = await api.post('/api/posts/${post.id}/share');
      final i = posts.indexWhere((p) => p.id == post.id);
      if (i != -1) {
        posts[i] = posts[i].copyWith(sharesCount: data['sharesCount'] as int);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<List<CommentModel>> fetchComments(String postId) async {
    final data = await api.get('/api/posts/$postId/comments');
    return (data['comments'] as List)
        .map((e) => CommentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<CommentModel> addComment(String postId, String body) async {
    final data = await api.post('/api/posts/$postId/comments', body: {'body': body});
    final idx = posts.indexWhere((p) => p.id == postId);
    if (idx != -1) {
      posts[idx] = posts[idx].copyWith(commentsCount: data['commentsCount'] as int);
      notifyListeners();
    }
    return CommentModel.fromJson(data['comment'] as Map<String, dynamic>);
  }

  Future<bool> toggleFollow(String userId) async {
    final data = await api.post('/api/users/$userId/follow');
    final isFollowing = data['isFollowing'] == true;
    final followersCount = data['followersCount'] as int;
    posts = posts.map((p) {
      if (p.author.id == userId) {
        return p.copyWith(
          author: p.author.copyWith(isFollowing: isFollowing, followersCount: followersCount),
        );
      }
      return p;
    }).toList();
    notifyListeners();
    return isFollowing;
  }

  // ---- Voice Rooms Lobby ----
  Future<void> loadRooms({String? query}) async {
    try {
      final data = await api.get('/api/rooms', query: {
        'language': selectedLanguage,
        'topic': selectedTopic,
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      });
      rooms = (data['rooms'] as List)
          .map((e) => RoomSummary.fromJson(e as Map<String, dynamic>))
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<RoomSummary> createRoom({
    required String title,
    required String description,
    required String topic,
    required String language,
    required String themeKey,
  }) async {
    final data = await api.post('/api/rooms', body: {
      'title': title,
      'description': description,
      'topic': topic,
      'language': language,
      'themeKey': themeKey,
    });
    final room = RoomSummary.fromJson(data['room'] as Map<String, dynamic>);
    rooms = [room, ...rooms];
    notifyListeners();
    return room;
  }

  // ---- Gifts & Wallet ----
  Future<void> loadGifts() async {
    try {
      final data = await api.get('/api/wallet/gifts');
      gifts = (data['gifts'] as List)
          .map((e) => GiftModel.fromJson(e as Map<String, dynamic>))
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadWallet() async {
    if (!isAuthenticated) return;
    try {
      final data = await api.get('/api/wallet');
      final coins = data['coins'] as int;
      canClaimDaily = data['canClaimDaily'] == true;
      dailyBonusAmount = (data['dailyBonusAmount'] ?? 100) as int;
      transactions = (data['transactions'] as List)
          .map((e) => WalletTransaction.fromJson(e as Map<String, dynamic>))
          .toList();
      if (currentUser != null) {
        currentUser = currentUser!.copyWith(coins: coins);
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<int> claimDailyBonus() async {
    final data = await api.post('/api/wallet/claim-daily');
    final coins = data['coins'] as int;
    final claimed = data['claimed'] as int;
    canClaimDaily = false;
    if (currentUser != null) {
      currentUser = currentUser!.copyWith(coins: coins);
    }
    await loadWallet();
    return claimed;
  }

  Future<int> sendGift({
    required String giftId,
    required String receiverId,
    String? roomId,
    int quantity = 1,
  }) async {
    final data = await api.post('/api/wallet/gifts/send', body: {
      'giftId': giftId,
      'receiverId': receiverId,
      'roomId': ?roomId,
      'quantity': quantity,
    });
    final coins = data['coins'] as int;
    if (currentUser != null) {
      currentUser = currentUser!.copyWith(coins: coins);
    }
    notifyListeners();
    await loadWallet();
    return coins;
  }
}
