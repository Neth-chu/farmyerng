import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// In-memory stand-in for the Laravel /api/v1/auth endpoints, for widget
/// tests. Responses follow the real API's JSON (see backend tests).
class FakeAuthBackend {
  final users = <String, FakeUser>{};
  final codes = <String, _Code>{}; // "$email|$purpose"
  final sentCodes = <String>[];

  /// Phones that asked for a Telegram code link.
  final telegramCodeRequests = <String>[];
  final tokens = <String, String>{}; // token → email
  bool offline = false;

  /// False like AUTH_OTP_REQUIRED=false: sign-up signs in without a code.
  bool codesRequired = true;
  int _ids = 0;

  void addUser(
    String email,
    String password, {
    String name = 'Dara Sok',
    bool verified = true,
  }) {
    users[email] = FakeUser(++_ids, name, email, password, verified);
  }

  /// An account that signs in by [phone] (+85512345678) on the farmer
  /// sign-in. With [farmer] false it is a customer account.
  void addPhoneUser(
    String phone,
    String password, {
    String name = 'Sokha Chea',
    bool farmer = true,
    bool verified = true,
  }) {
    users['$phone@phone'] =
        FakeUser(++_ids, name, '$phone@phone', password, verified)
          ..phone = phone
          ..farmer = farmer;
  }

  /// The last phone number sent to farmer/login.
  String? lastFarmerPhone;

  http.Client get client => MockClient(_handle);

  /// Product counts the farmer dashboard reports.
  int farmProducts = 0;
  int farmActiveProducts = 0;
  String farmName = 'Sokha Farm';

  String? lastCode(String email, [String purpose = 'verify_email']) =>
      codes['$email|$purpose']?.code;

  /// Listings GET farmer/products returns, in the API's JSON shape.
  final listings = <Map<String, dynamic>>[];

  /// Fields and new photo count of the last POST farmer/products/{id}.
  Map<String, String>? lastEdit;
  int lastEditPhotos = 0;

  /// Bodies of PATCH farmer/products/{id}, in order.
  final productUpdates = <Map<String, dynamic>>[];

  /// Adds a listing for GET farmer/products, newest first.
  Map<String, dynamic> addListing(
    String name, {
    String status = 'published',
    String category = 'fruits',
    double? price = 2.5,
    String unit = 'kg',
    double? stock = 120,
    double? alertBelow = 10,
    String? availability,
    bool photo = false,
    String? publishAt,
  }) {
    final id = 100 + listings.length;
    final listing = <String, dynamic>{
      'id': id,
      'status': status,
      'publish_at': publishAt,
      'name': name,
      'category': category,
      'emoji': category == 'fruits' ? '🥭' : '🥬',
      'description': 'Sweet and fresh.',
      'variety': '',
      'location': {'province': 'Kampot', 'district': ''},
      'photos': [
        if (photo)
          {'id': 1, 'url': 'http://localhost/p/$id.jpg', 'position': 0},
      ],
      'price': price,
      'unit': unit,
      'stock': {
        'quantity': stock,
        'unit': unit,
        'alert_below': alertBelow,
        'availability':
            availability ??
            (stock != null && stock <= 0 ? 'out_of_stock' : 'available'),
      },
      'quality': <String, dynamic>{},
      'delivery': {'farm_pickup': true, 'delivery': false, 'areas': <String>[]},
      'created_at': DateTime(2026, 12, 1 + listings.length).toIso8601String(),
    };
    listings.insert(0, listing);
    return listing;
  }

  http.Response _listProducts(http.Request req) {
    final u = _auth(req);
    if (u == null) return _json(401, {'message': 'Unauthenticated.'});
    if (!u.farmer) return _json(403, {'message': 'Not a farmer.'});
    return _json(200, {'data': listings});
  }

  /// PATCH and DELETE farmer/products/{id}, with the service's rules.
  http.Response _changeProduct(http.Request req, int id) {
    final u = _auth(req);
    if (u == null) return _json(401, {'message': 'Unauthenticated.'});
    final listing = listings.where((l) => l['id'] == id).firstOrNull;
    if (listing == null) return _json(404, {'message': 'Not found.'});
    if (req.method == 'POST') return _editProduct(req, listing);
    if (req.method == 'DELETE') {
      listings.remove(listing);
      return http.Response('', 204);
    }
    final changes = jsonDecode(req.body) as Map<String, dynamic>;
    productUpdates.add(changes);
    final stock = listing['stock'] as Map<String, dynamic>;
    if (changes['status'] == 'published' &&
        (listing['price'] == null ||
            stock['quantity'] == null ||
            (listing['photos'] as List).isEmpty)) {
      return _json(422, {
        'message': 'Invalid.',
        'errors': {
          'status': [
            'Add a category, a price, stock and a photo before publishing.',
          ],
        },
      });
    }
    if (changes['status'] case final String status) {
      listing['status'] = status;
    }
    if (changes['price'] case final num price) listing['price'] = price;
    if (changes['stock_quantity'] case final num qty) {
      stock['quantity'] = qty;
      if (qty <= 0) {
        stock['availability'] = 'out_of_stock';
      } else if (stock['availability'] == 'out_of_stock') {
        stock['availability'] = 'available';
      }
    }
    return _json(200, {'data': listing});
  }

  /// Fields and photo count of the last POST farmer/products.
  Map<String, String>? lastProduct;
  int lastProductPhotos = 0;

  Future<http.Response> _handle(http.Request req) async {
    if (offline) throw http.ClientException('offline');
    if (req.url.path == '/api/v1/categories') {
      return _json(200, {
        'data': [
          {'id': 'fruits', 'label': 'Fruits', 'emoji': '🥭'},
          {'id': 'vegetables', 'label': 'Vegetables', 'emoji': '🥬'},
        ],
      });
    }
    if (req.url.path == '/api/v1/farmer/products') {
      return req.method == 'GET' ? _listProducts(req) : _createProduct(req);
    }
    final one = RegExp(
      r'^/api/v1/farmer/products/(\d+)$',
    ).firstMatch(req.url.path);
    if (one != null) return _changeProduct(req, int.parse(one.group(1)!));
    final body = req.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(req.body) as Map<String, dynamic>;
    final email = (body['email'] as String?)?.trim().toLowerCase();
    final path = req.url.path.replaceFirst('/api/v1/auth/', '');

    switch (path) {
      case 'register':
        if (users.containsKey(email)) {
          return _json(422, {
            'message': 'An account with this email already exists.',
            'errors': {
              'email': [
                'An account with this email already exists. Sign in instead.',
              ],
            },
          });
        }
        users[email!] = FakeUser(
          ++_ids,
          body['name'],
          email,
          body['password'],
          false,
        );
        if (!codesRequired) {
          return _signedIn(users[email]!, extra: {'is_new_user': true});
        }
        _send(email, 'verify_email');
        return _json(201, {
          'message': 'We sent a 6-digit code to your email.',
          'email': email,
          'verification_required': true,
          'resend_in': 60,
          'expires_in': 300,
        });
      case 'login':
        final u = users[email];
        if (u == null || u.password != body['password']) {
          return _json(422, {
            'message': 'These credentials do not match our records.',
            'errors': {
              'email': ['These credentials do not match our records.'],
            },
          });
        }
        if (!u.verified) {
          _send(email!, 'verify_email');
          return _json(403, {
            'message':
                'Please verify your email address first. We sent you a code.',
            'error': 'email_not_verified',
            'email': email,
            'resend_in': 60,
          });
        }
        return _signedIn(u);
      case 'farmer/login':
        final phone = body['phone'] as String?;
        lastFarmerPhone = phone;
        final u = users['$phone@phone'];
        if (u == null || u.password != body['password']) {
          return _json(422, {
            'message': 'Phone number or password is incorrect.',
            'errors': {
              'phone': ['Phone number or password is incorrect.'],
            },
          });
        }
        if (!u.farmer) {
          return _json(403, {
            'message': 'This phone number belongs to a customer account.',
            'error': 'wrong_account_type',
            'account_type': 'customer',
          });
        }
        if (!u.verified) {
          _send(phone!, 'verify_phone');
          return _json(403, {
            'message':
                'Please verify your phone number first. We sent you a code.',
            'error': 'phone_not_verified',
            'phone': phone,
            'resend_in': 60,
          });
        }
        return _signedIn(u);
      case 'farmer/register':
        final phone = body['phone'] as String;
        final existing = users['$phone@phone'];
        if (existing != null && existing.verified) {
          return _json(422, {
            'message':
                'An account with this phone number already exists. Sign in instead.',
            'errors': {
              'phone': [
                'An account with this phone number already exists. Sign in instead.',
              ],
            },
          });
        }
        addPhoneUser(
          phone,
          body['password'] as String,
          name: body['name'] as String,
          verified: false,
        );
        if (!codesRequired) {
          return _signedIn(
            users['$phone@phone']!,
            extra: {'is_new_user': true},
          );
        }
        _send(phone, 'verify_phone');
        return _json(201, {
          'phone': phone,
          'verification_required': true,
          'resend_in': 60,
          'expires_in': 300,
        });
      case 'farmer/telegram-code':
        telegramCodeRequests.add(body['phone'] as String);
        return _json(200, {
          'bot_url': 'https://t.me/FarmYerngBot?start=v_abc',
          'expires_in': 600,
        });
      case 'farmer/resend-otp':
        final phone = body['phone'] as String;
        if (users['$phone@phone']?.verified == false) {
          _send(phone, 'verify_phone');
        }
        return _json(200, {'resend_in': 60, 'expires_in': 300});
      case 'farmer/verify-otp':
        final phone = body['phone'] as String;
        final c = codes['$phone|verify_phone'];
        if (c == null || c.used) {
          return _json(422, {
            'message': 'This code is not valid. Request a new one.',
            'error': 'otp_invalid',
          });
        }
        if (c.code != body['otp']) {
          c.attempts++;
          final left = 5 - c.attempts;
          return _json(422, {
            'message': 'Incorrect code. $left attempts left.',
            'error': 'otp_incorrect',
            'attempts_left': left,
          });
        }
        c.used = true;
        final u = users['$phone@phone']!..verified = true;
        return _signedIn(u, extra: {'is_new_user': true});
      case 'verify-otp':
      case 'verify-reset-otp':
        final purpose = path == 'verify-otp'
            ? 'verify_email'
            : 'reset_password';
        final c = codes['$email|$purpose'];
        if (c == null || c.used) {
          return _json(422, {
            'message': 'This code is not valid. Request a new one.',
            'error': 'otp_invalid',
          });
        }
        if (c.attempts >= 5) {
          return _json(429, {
            'message': 'Too many wrong codes. Request a new one.',
            'error': 'otp_locked',
          });
        }
        if (c.code != body['otp']) {
          c.attempts++;
          final left = 5 - c.attempts;
          return left > 0
              ? _json(422, {
                  'message': 'Incorrect code. $left attempts left.',
                  'error': 'otp_incorrect',
                  'attempts_left': left,
                })
              : _json(429, {
                  'message': 'Too many wrong codes. Request a new one.',
                  'error': 'otp_locked',
                  'attempts_left': 0,
                });
        }
        c.used = true;
        final u = users[email]!;
        if (purpose == 'verify_email') {
          u.verified = true;
          return _signedIn(u, extra: {'message': 'Your email is verified.'});
        }
        c.resetToken = 'r' * 64;
        return _json(200, {
          'message': 'Code verified.',
          'reset_token': c.resetToken,
          'expires_in': 600,
        });
      case 'send-otp':
      case 'resend-otp':
      case 'forgot-password':
        final purpose = path == 'forgot-password'
            ? 'reset_password'
            : body['purpose'] as String? ?? 'verify_email';
        final u = users[email];
        if (u != null && (purpose == 'reset_password' || !u.verified)) {
          _send(email!, purpose);
        }
        return _json(200, {
          'message': 'If this email needs a code, we have sent one.',
          'resend_in': 60,
          'expires_in': 300,
        });
      case 'reset-password':
        final c = codes['$email|reset_password'];
        if (c == null ||
            c.resetToken == null ||
            c.resetToken != body['reset_token']) {
          return _json(422, {
            'message':
                'This reset session has expired. Please request a new code.',
            'error': 'reset_token_invalid',
          });
        }
        c.resetToken = null;
        users[email]!.password = body['password'];
        tokens.removeWhere((_, e) => e == email);
        return _json(200, {
          'message': 'Your password has been changed. Please sign in.',
        });
      case 'google':
        if (body['id_token'] != 'valid-google-token') {
          return _json(401, {
            'message': 'Google sign-in failed. Please try again.',
            'error': 'google_token_invalid',
          });
        }
        final isNew = !users.containsKey('google.user@gmail.com');
        users.putIfAbsent(
          'google.user@gmail.com',
          () => FakeUser(
            ++_ids,
            'Google User',
            'google.user@gmail.com',
            null,
            true,
          ),
        );
        return _signedIn(
          users['google.user@gmail.com']!,
          extra: {'is_new_user': isNew},
        );
      case 'me':
        final u = _auth(req);
        return u == null
            ? _json(401, {'message': 'Unauthenticated.'})
            : _json(200, {'data': u.json});
      case '/api/v1/farmer/dashboard':
        final u = _auth(req);
        if (u == null) return _json(401, {'message': 'Unauthenticated.'});
        if (!u.farmer) return _json(403, {'message': 'Not a farmer.'});
        List<Map<String, dynamic>> zeros(List<String> labels) => [
          for (final l in labels) {'label': l, 'amount': 0},
        ];
        return _json(200, {
          'data': {
            'farm': {
              'id': 1,
              'name': farmName,
              'province': null,
              'emoji': '🌾',
            },
            'products': {'total': farmProducts, 'active': farmActiveProducts},
            'orders': {'total': 0, 'today': 0, 'recent': <Object>[]},
            'sales': {
              'total': 0,
              'since': null,
              'overview': {
                'daily': zeros(['12am', '4am', '8am', '12pm', '4pm', '8pm']),
                'weekly': zeros([
                  'Sat',
                  'Sun',
                  'Mon',
                  'Tue',
                  'Wed',
                  'Thu',
                  'Fri',
                ]),
                'monthly': zeros(['Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']),
              },
            },
            'stock': null,
          },
        });
      case 'logout':
        final token = req.headers['Authorization']?.replaceFirst('Bearer ', '');
        tokens.remove(token);
        return http.Response('', 204);
    }
    return _json(404, {'message': 'Not found'});
  }

  /// Reads the multipart form and applies a few of the server's rules.
  http.Response _createProduct(http.Request req) {
    final u = _auth(req);
    if (u == null) return _json(401, {'message': 'Unauthenticated.'});
    if (!u.farmer) return _json(403, {'message': 'Not a farmer.'});

    final (fields, photos) = _multipart(req);
    lastProduct = fields;
    lastProductPhotos = photos;

    final errors = <String, List<String>>{};
    final price = double.tryParse(fields['price'] ?? '');
    if (price != null && price > 1000) {
      errors['price'] = ['The price must not be greater than 1000.'];
    }
    if (fields['status'] != 'draft' && photos == 0) {
      errors['photos'] = ['Add at least 1 photo of your product.'];
    }
    if (errors.isNotEmpty) {
      return _json(422, {'message': 'Invalid.', 'errors': errors});
    }
    farmProducts++;
    if (fields['status'] == 'published') farmActiveProducts++;
    return _json(201, {
      'data': {'id': farmProducts, 'status': fields['status']},
    });
  }

  /// Text fields and the number of files of a multipart request.
  (Map<String, String>, int) _multipart(http.Request req) {
    final body = latin1.decode(req.bodyBytes);
    final fields = <String, String>{};
    var photos = 0;
    final part = RegExp(
      r'name="([^"]+)"(; filename="[^"]*")?\r\n(?:[^\r]*\r\n)*?\r\n',
    );
    for (final m in part.allMatches(body)) {
      if (m.group(2) != null) {
        photos++;
        continue;
      }
      final start = m.end;
      final end = body.indexOf('\r\n--', start);
      fields[m.group(1)!] = utf8.decode(
        latin1.encode(body.substring(start, end)),
      );
    }
    return (fields, photos);
  }

  /// POST farmer/products/{id}: the edit form, with the server's rules.
  http.Response _editProduct(http.Request req, Map<String, dynamic> listing) {
    final (fields, added) = _multipart(req);
    lastEdit = fields;
    lastEditPhotos = added;
    final remove = {
      for (final e in fields.entries)
        if (e.key.startsWith('remove_photos')) int.parse(e.value),
    };
    final photos = [
      for (final p in listing['photos'] as List)
        if (!remove.contains((p as Map)['id'])) p,
    ];
    final draft = listing['status'] == 'draft';
    final errors = <String, List<String>>{};
    if ((fields['name'] ?? listing['name']).toString().trim().isEmpty) {
      errors['name'] = ['Enter the product name.'];
    }
    if (!draft && fields['price'] == '') {
      errors['price'] = ['Enter a selling price.'];
    }
    if (!draft && photos.length + added == 0) {
      errors['photos'] = ['Add at least 1 photo of your product.'];
    }
    if (errors.isNotEmpty) {
      return _json(422, {'message': 'Invalid.', 'errors': errors});
    }
    double? number(String key) => double.tryParse(fields[key] ?? '');
    final stock = listing['stock'] as Map<String, dynamic>;
    listing
      ..['name'] = fields['name'] ?? listing['name']
      ..['description'] = fields['description'] ?? listing['description']
      ..['category'] = fields['category'] ?? listing['category']
      ..['price'] = fields.containsKey('price')
          ? number('price')
          : listing['price']
      ..['unit'] = fields['unit'] ?? listing['unit'];
    if (fields.containsKey('stock_quantity')) {
      stock['quantity'] = number('stock_quantity');
      stock['availability'] = (number('stock_quantity') ?? 1) <= 0
          ? 'out_of_stock'
          : 'available';
    }
    var nextId = 900;
    listing['photos'] = [
      ...photos,
      for (var i = 0; i < added; i++)
        {'id': nextId++, 'url': 'http://localhost/new/$i.jpg', 'position': 0},
    ];
    return _json(200, {'data': listing});
  }

  FakeUser? _auth(http.Request req) {
    final token = req.headers['Authorization']?.replaceFirst('Bearer ', '');
    final email = tokens[token];
    return email == null ? null : users[email];
  }

  void _send(String email, String purpose) {
    final code = (100000 + sentCodes.length * 7919 % 899999).toString();
    codes['$email|$purpose'] = _Code(code);
    sentCodes.add(code);
  }

  http.Response _signedIn(FakeUser u, {Map<String, dynamic> extra = const {}}) {
    final token = '${u.id}|token${tokens.length}';
    tokens[token] = u.email;
    return _json(200, {'user': u.json, 'token': token, ...extra});
  }

  http.Response _json(int status, Map<String, dynamic> body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

class FakeUser {
  FakeUser(this.id, this.name, this.email, this.password, this.verified);

  final int id;
  final String name;
  final String email;
  String? password;
  bool verified;
  String? phone;
  bool farmer = false;

  Map<String, dynamic> get json => {
    'id': id,
    'name': name,
    'email': phone == null ? email : null,
    'phone': phone,
    'account_type': farmer ? 'farmer' : 'customer',
    'email_verified': verified,
    'avatar': null,
    'has_password': password != null,
    'google_linked': password == null,
    'telegram_username': null,
  };
}

class _Code {
  _Code(this.code);

  final String code;
  int attempts = 0;
  bool used = false;
  String? resetToken;
}
