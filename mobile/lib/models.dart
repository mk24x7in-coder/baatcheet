class UserModel {
  final String id;
  final String username;
  final String displayName;
  final String bio;
  final String language;
  final String avatarColor;
  final bool isVerified;
  final int followersCount;
  final int followingCount;
  final int postsCount;
  final int giftsReceived;
  final bool isFollowing;
  final int? coins;
  final String? phone;

  UserModel({
    required this.id,
    required this.username,
    required this.displayName,
    this.bio = '',
    this.language = 'hi',
    this.avatarColor = '#FF5722',
    this.isVerified = false,
    this.followersCount = 0,
    this.followingCount = 0,
    this.postsCount = 0,
    this.giftsReceived = 0,
    this.isFollowing = false,
    this.coins,
    this.phone,
  });

  factory UserModel.fromJson(Map<String, dynamic> j) => UserModel(
        id: j['id'] as String,
        username: (j['username'] ?? '') as String,
        displayName: (j['displayName'] ?? j['username'] ?? 'User') as String,
        bio: (j['bio'] ?? '') as String,
        language: (j['language'] ?? 'hi') as String,
        avatarColor: (j['avatarColor'] ?? '#FF5722') as String,
        isVerified: j['isVerified'] == true,
        followersCount: (j['followersCount'] ?? 0) as int,
        followingCount: (j['followingCount'] ?? 0) as int,
        postsCount: (j['postsCount'] ?? 0) as int,
        giftsReceived: (j['giftsReceived'] ?? 0) as int,
        isFollowing: j['isFollowing'] == true,
        coins: j['coins'] as int?,
        phone: j['phone'] as String?,
      );

  UserModel copyWith({
    String? displayName,
    String? bio,
    String? language,
    int? followersCount,
    bool? isFollowing,
    int? coins,
  }) =>
      UserModel(
        id: id,
        username: username,
        displayName: displayName ?? this.displayName,
        bio: bio ?? this.bio,
        language: language ?? this.language,
        avatarColor: avatarColor,
        isVerified: isVerified,
        followersCount: followersCount ?? this.followersCount,
        followingCount: followingCount,
        postsCount: postsCount,
        giftsReceived: giftsReceived,
        isFollowing: isFollowing ?? this.isFollowing,
        coins: coins ?? this.coins,
        phone: phone,
      );
}

class PostModel {
  final String id;
  final String content;
  final String topic;
  final String language;
  final String themeKey;
  final String? imageUrl;
  final int likesCount;
  final int commentsCount;
  final int sharesCount;
  final bool isLiked;
  final String createdAt;
  final UserModel author;

  PostModel({
    required this.id,
    required this.content,
    required this.topic,
    required this.language,
    required this.themeKey,
    this.imageUrl,
    required this.likesCount,
    required this.commentsCount,
    required this.sharesCount,
    required this.isLiked,
    required this.createdAt,
    required this.author,
  });

  factory PostModel.fromJson(Map<String, dynamic> j) => PostModel(
        id: j['id'] as String,
        content: (j['content'] ?? '') as String,
        topic: (j['topic'] ?? 'Shayari') as String,
        language: (j['language'] ?? 'hi') as String,
        themeKey: (j['themeKey'] ?? 'saffron') as String,
        imageUrl: j['imageUrl'] as String?,
        likesCount: (j['likesCount'] ?? 0) as int,
        commentsCount: (j['commentsCount'] ?? 0) as int,
        sharesCount: (j['sharesCount'] ?? 0) as int,
        isLiked: j['isLiked'] == true,
        createdAt: (j['createdAt'] ?? '') as String,
        author: UserModel.fromJson(j['author'] as Map<String, dynamic>),
      );

  PostModel copyWith({
    int? likesCount,
    int? commentsCount,
    int? sharesCount,
    bool? isLiked,
    UserModel? author,
  }) =>
      PostModel(
        id: id,
        content: content,
        topic: topic,
        language: language,
        themeKey: themeKey,
        imageUrl: imageUrl,
        likesCount: likesCount ?? this.likesCount,
        commentsCount: commentsCount ?? this.commentsCount,
        sharesCount: sharesCount ?? this.sharesCount,
        isLiked: isLiked ?? this.isLiked,
        createdAt: createdAt,
        author: author ?? this.author,
      );
}

class CommentModel {
  final String id;
  final String body;
  final String createdAt;
  final UserModel author;

  CommentModel({
    required this.id,
    required this.body,
    required this.createdAt,
    required this.author,
  });

  factory CommentModel.fromJson(Map<String, dynamic> j) => CommentModel(
        id: j['id'] as String,
        body: (j['body'] ?? '') as String,
        createdAt: (j['createdAt'] ?? '') as String,
        author: UserModel.fromJson(j['author'] as Map<String, dynamic>),
      );
}

class GiftModel {
  final String id;
  final String name;
  final String hindiName;
  final String emoji;
  final int coinCost;

  GiftModel({
    required this.id,
    required this.name,
    required this.hindiName,
    required this.emoji,
    required this.coinCost,
  });

  factory GiftModel.fromJson(Map<String, dynamic> j) => GiftModel(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        hindiName: (j['hindiName'] ?? j['name'] ?? '') as String,
        emoji: (j['emoji'] ?? '🎁') as String,
        coinCost: (j['coinCost'] ?? 10) as int,
      );
}

class WalletTransaction {
  final String id;
  final String type;
  final int amount;
  final String description;
  final String createdAt;

  WalletTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.description,
    required this.createdAt,
  });

  factory WalletTransaction.fromJson(Map<String, dynamic> j) => WalletTransaction(
        id: j['id'] as String,
        type: (j['type'] ?? '') as String,
        amount: (j['amount'] ?? 0) as int,
        description: (j['description'] ?? '') as String,
        createdAt: (j['createdAt'] ?? '') as String,
      );
}

class RoomSummary {
  final String id;
  final String title;
  final String description;
  final String topic;
  final String language;
  final String themeKey;
  final int maxSeats;
  final bool isLive;
  final UserModel host;
  final int participantCount;
  final int speakerCount;
  final List<UserModel> speakersPreview;

  RoomSummary({
    required this.id,
    required this.title,
    required this.description,
    required this.topic,
    required this.language,
    required this.themeKey,
    required this.maxSeats,
    required this.isLive,
    required this.host,
    required this.participantCount,
    required this.speakerCount,
    required this.speakersPreview,
  });

  factory RoomSummary.fromJson(Map<String, dynamic> j) => RoomSummary(
        id: j['id'] as String,
        title: (j['title'] ?? '') as String,
        description: (j['description'] ?? '') as String,
        topic: (j['topic'] ?? 'Dosti') as String,
        language: (j['language'] ?? 'hi') as String,
        themeKey: (j['themeKey'] ?? 'midnight') as String,
        maxSeats: (j['maxSeats'] ?? 8) as int,
        isLive: j['isLive'] != false,
        host: UserModel.fromJson(j['host'] as Map<String, dynamic>),
        participantCount: (j['participantCount'] ?? 0) as int,
        speakerCount: (j['speakerCount'] ?? 0) as int,
        speakersPreview: ((j['speakersPreview'] as List?) ?? [])
            .map((e) => UserModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class RoomSeat {
  final int seatIndex;
  final UserModel? user;
  final String? socketId;
  final bool isMuted;
  final bool isSpeaking;
  final bool isLocked;

  RoomSeat({
    required this.seatIndex,
    this.user,
    this.socketId,
    this.isMuted = true,
    this.isSpeaking = false,
    this.isLocked = false,
  });

  factory RoomSeat.fromJson(Map<String, dynamic> j) => RoomSeat(
        seatIndex: (j['seatIndex'] ?? 0) as int,
        user: j['user'] != null ? UserModel.fromJson(j['user'] as Map<String, dynamic>) : null,
        socketId: j['socketId'] as String?,
        isMuted: j['isMuted'] != false,
        isSpeaking: j['isSpeaking'] == true,
        isLocked: j['isLocked'] == true,
      );

  RoomSeat copyWith({bool? isSpeaking, bool? isMuted}) => RoomSeat(
        seatIndex: seatIndex,
        user: user,
        socketId: socketId,
        isMuted: isMuted ?? this.isMuted,
        isSpeaking: isSpeaking ?? this.isSpeaking,
        isLocked: isLocked,
      );
}

class RaisedHandItem {
  final UserModel user;
  final String socketId;
  final String requestedAt;

  RaisedHandItem({
    required this.user,
    required this.socketId,
    required this.requestedAt,
  });

  factory RaisedHandItem.fromJson(Map<String, dynamic> j) => RaisedHandItem(
        user: UserModel.fromJson(j['user'] as Map<String, dynamic>),
        socketId: (j['socketId'] ?? '') as String,
        requestedAt: (j['requestedAt'] ?? '') as String,
      );
}

class RoomListenerItem {
  final String socketId;
  final UserModel user;
  final int? seatIndex;

  RoomListenerItem({
    required this.socketId,
    required this.user,
    this.seatIndex,
  });

  factory RoomListenerItem.fromJson(Map<String, dynamic> j) => RoomListenerItem(
        socketId: (j['socketId'] ?? '') as String,
        user: UserModel.fromJson(j['user'] as Map<String, dynamic>),
        seatIndex: j['seatIndex'] as int?,
      );
}

class RoomMessage {
  final String id;
  final String body;
  final String kind;
  final String createdAt;
  final UserModel user;

  RoomMessage({
    required this.id,
    required this.body,
    required this.kind,
    required this.createdAt,
    required this.user,
  });

  factory RoomMessage.fromJson(Map<String, dynamic> j) => RoomMessage(
        id: j['id'] as String,
        body: (j['body'] ?? '') as String,
        kind: (j['kind'] ?? 'text') as String,
        createdAt: (j['createdAt'] ?? '') as String,
        user: UserModel.fromJson(j['user'] as Map<String, dynamic>),
      );
}

class RoomDetail extends RoomSummary {
  final List<RoomSeat> seats;
  final List<RaisedHandItem> raisedHands;
  final List<RoomListenerItem> listeners;
  final List<RoomMessage> messages;

  RoomDetail({
    required super.id,
    required super.title,
    required super.description,
    required super.topic,
    required super.language,
    required super.themeKey,
    required super.maxSeats,
    required super.isLive,
    required super.host,
    required super.participantCount,
    required super.speakerCount,
    required super.speakersPreview,
    required this.seats,
    required this.raisedHands,
    required this.listeners,
    required this.messages,
  });

  factory RoomDetail.fromJson(Map<String, dynamic> j) => RoomDetail(
        id: j['id'] as String,
        title: (j['title'] ?? '') as String,
        description: (j['description'] ?? '') as String,
        topic: (j['topic'] ?? 'Dosti') as String,
        language: (j['language'] ?? 'hi') as String,
        themeKey: (j['themeKey'] ?? 'midnight') as String,
        maxSeats: (j['maxSeats'] ?? 8) as int,
        isLive: j['isLive'] != false,
        host: UserModel.fromJson(j['host'] as Map<String, dynamic>),
        participantCount: (j['participantCount'] ?? 0) as int,
        speakerCount: (j['speakerCount'] ?? 0) as int,
        speakersPreview: ((j['speakersPreview'] as List?) ?? [])
            .map((e) => UserModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        seats: ((j['seats'] as List?) ?? [])
            .map((e) => RoomSeat.fromJson(e as Map<String, dynamic>))
            .toList(),
        raisedHands: ((j['raisedHands'] as List?) ?? [])
            .map((e) => RaisedHandItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        listeners: ((j['listeners'] as List?) ?? [])
            .map((e) => RoomListenerItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        messages: ((j['messages'] as List?) ?? [])
            .map((e) => RoomMessage.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class GiftBannerEvent {
  final String id;
  final GiftModel gift;
  final UserModel sender;
  final UserModel receiver;
  final int quantity;
  final int totalCoins;

  GiftBannerEvent({
    required this.id,
    required this.gift,
    required this.sender,
    required this.receiver,
    required this.quantity,
    required this.totalCoins,
  });

  factory GiftBannerEvent.fromJson(Map<String, dynamic> j) => GiftBannerEvent(
        id: (j['id'] ?? '') as String,
        gift: GiftModel.fromJson(j['gift'] as Map<String, dynamic>),
        sender: UserModel.fromJson(j['sender'] as Map<String, dynamic>),
        receiver: UserModel.fromJson(j['receiver'] as Map<String, dynamic>),
        quantity: (j['quantity'] ?? 1) as int,
        totalCoins: (j['totalCoins'] ?? 0) as int,
      );
}

class FloatingEmojiEvent {
  final String id;
  final String emoji;
  final double startX; // 0..1

  FloatingEmojiEvent({required this.id, required this.emoji, required this.startX});
}
