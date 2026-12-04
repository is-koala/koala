import 'package:material_ui/material_ui.dart';
import 'package:koala/product/models/user_block.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/services/user_block_service.dart';
import 'package:koala/product/utils/result.dart';

/// Engellenenler listesi; sayfalı değil.
class BlockedUsersViewModel extends ChangeNotifier {
  BlockedUsersViewModel({UserBlockService? service})
    : _service = service ?? UserBlockService();

  final UserBlockService _service;

  List<UserBlock> _blocks = const [];
  bool _isLoading = true;
  bool _isWorking = false;
  String? _errorMessage;
  bool _disposed = false;

  List<UserBlock> get blocks => _blocks;

  bool get isLoading => _isLoading;

  bool get isWorking => _isWorking;

  String? get errorMessage => _errorMessage;

  Future<void> load({bool silent = false}) async {
    if (!silent) _set(() => _isLoading = true);

    try {
      final blocks = await _service.fetchMyBlocks();
      _set(() {
        _blocks = blocks;
        _errorMessage = null;
      });
    } on ApiException catch (error) {
      _set(() => _errorMessage = error.message);
    } finally {
      _set(() => _isLoading = false);
    }
  }

  /// Engeli kaldırır ve satırı yerelde düşürür; uç idempotent, başka satırı
  /// etkilemez. Başka kaldırma sürerken `null`.
  Future<Result<void>?> unblock(UserBlock block) async {
    if (_isWorking) return null;
    _set(() => _isWorking = true);
    final result = await Result.guard(() => _service.unblock(block.blocked.id));
    _set(() {
      if (result is Ok) {
        _blocks = _blocks.where((other) => other.id != block.id).toList();
      }
      _isWorking = false;
    });
    return result;
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
