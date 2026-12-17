// UU-Remote style client preferences (ported from the OpenParsec Android fork).
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/platform_model.dart';

class UuPrefs {
  static const _kHostOsPrefix = 'uu-host-os-'; // per peer: 'mac' | 'win' | ''
  static const _kCtrlAsCmd = 'uu-ctrl-as-cmd'; // 'N' disables
  static const _kShiftIme = 'uu-shift-switch-ime'; // 'N' disables
  static const _kLocalCaps = 'uu-local-caps'; // 'N' disables
  static const _kSideBar = 'uu-side-bar'; // 'N' disables

  static String _get(String k) {
    try {
      return bind.mainGetLocalOption(key: k);
    } catch (_) {
      return '';
    }
  }

  static void _set(String k, String v) {
    bind.mainSetLocalOption(key: k, value: v);
  }

  static bool _on(String k) => _get(k) != 'N';

  static bool get ctrlAsCmd => _on(_kCtrlAsCmd);
  static set ctrlAsCmd(bool v) => _set(_kCtrlAsCmd, v ? '' : 'N');
  static bool get shiftSwitchesIme => _on(_kShiftIme);
  static set shiftSwitchesIme(bool v) => _set(_kShiftIme, v ? '' : 'N');
  static bool get localCaps => _on(_kLocalCaps);
  static set localCaps(bool v) => _set(_kLocalCaps, v ? '' : 'N');
  static bool get sideBar => _on(_kSideBar);
  static set sideBar(bool v) => _set(_kSideBar, v ? '' : 'N');

  /// Saved override for this peer: 'mac', 'win' or '' (automatic).
  static String hostOsOverride(String peerId) => _get('$_kHostOsPrefix$peerId');
  static void setHostOsOverride(String peerId, String v) =>
      _set('$_kHostOsPrefix$peerId', v);

  /// Guess from the host name, like the OpenParsec build did.
  static bool? guessMacFromName(String? name) {
    final n = (name ?? '').toLowerCase();
    if (n.isEmpty) return null;
    if (n.contains('mac') ||
        n.contains('imac') ||
        n.contains('mini') ||
        n.contains('darwin') ||
        n.contains('apple')) return true;
    if (n.contains('win') || n.contains('desktop-') || n.contains('pc')) {
      return false;
    }
    return null;
  }

  /// Whether the host should be treated as a Mac.
  /// Order: per-host manual choice > platform reported by the host >
  /// guess from its name > Mac.
  static bool isMacHost(String peerId, String? platform, String? hostName) {
    final o = hostOsOverride(peerId);
    if (o == 'mac') return true;
    if (o == 'win') return false;
    if (platform != null && platform.isNotEmpty) {
      return platform == kPeerPlatformMacOS;
    }
    return guessMacFromName(hostName) ?? true;
  }
}
