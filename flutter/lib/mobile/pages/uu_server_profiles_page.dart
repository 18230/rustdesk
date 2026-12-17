// Saved ID / relay server profiles with one-tap switching, behind a local
// password. Nothing is built in: the list starts empty and the user adds
// their own servers. Only a salted hash of the password is stored.
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';

import '../../common.dart';
import '../../models/platform_model.dart';

const _kProfiles = 'uu-server-profiles';
const _kPwd = 'uu-server-pwd'; // "salt:hash"
const _kRounds = 20000;

class UuServerProfile {
  String name;
  String idServer;
  String relayServer;
  String key;
  String apiServer;
  UuServerProfile(
      {required this.name,
      this.idServer = '',
      this.relayServer = '',
      this.key = '',
      this.apiServer = ''});

  factory UuServerProfile.fromJson(Map<String, dynamic> j) => UuServerProfile(
      name: (j['name'] ?? '').toString(),
      idServer: (j['id'] ?? '').toString(),
      relayServer: (j['relay'] ?? '').toString(),
      key: (j['key'] ?? '').toString(),
      apiServer: (j['api'] ?? '').toString());

  Map<String, dynamic> toJson() => {
        'name': name,
        'id': idServer,
        'relay': relayServer,
        'key': key,
        'api': apiServer,
      };

  bool matches(ServerConfig c) =>
      c.idServer == idServer &&
      c.relayServer == relayServer &&
      c.key == key &&
      c.apiServer == apiServer;
}

class UuServerStore {
  static List<UuServerProfile> load() {
    try {
      final raw = bind.mainGetLocalOption(key: _kProfiles);
      if (raw.isEmpty) return [];
      return (jsonDecode(raw) as List)
          .map((e) => UuServerProfile.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<UuServerProfile> list) => bind.mainSetLocalOption(
      key: _kProfiles, value: jsonEncode(list.map((e) => e.toJson()).toList()));

  static bool get hasPassword => bind.mainGetLocalOption(key: _kPwd).isNotEmpty;

  static String _hash(String salt, String pwd) {
    List<int> d = utf8.encode('$salt:$pwd');
    for (var i = 0; i < _kRounds; i++) {
      d = sha256.convert(d).bytes;
    }
    return base64Encode(d);
  }

  static Future<void> setPassword(String pwd) {
    final r = Random.secure();
    final salt =
        base64Encode(List<int>.generate(16, (_) => r.nextInt(256)));
    return bind.mainSetLocalOption(key: _kPwd, value: '$salt:${_hash(salt, pwd)}');
  }

  static bool checkPassword(String pwd) {
    final v = bind.mainGetLocalOption(key: _kPwd);
    final i = v.indexOf(':');
    if (i <= 0) return false;
    return _hash(v.substring(0, i), pwd) == v.substring(i + 1);
  }
}

Future<ServerConfig> _currentConfig() async {
  Map<String, dynamic> options = {};
  try {
    options = jsonDecode(await bind.mainGetOptions());
  } catch (_) {}
  return ServerConfig.fromOptions(options);
}

/// Ask for (or, the first time, create) the password, then open the page.
Future<void> openUuServerProfiles(BuildContext context) async {
  final ok = UuServerStore.hasPassword
      ? await _askPassword(context)
      : await _createPassword(context, title: '首次使用：设置服务器配置密码');
  if (ok == true && context.mounted) {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => const UuServerProfilesPage()));
  }
}

Future<bool?> _askPassword(BuildContext context) {
  final ctrl = TextEditingController();
  String? err;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      void submit() {
        if (UuServerStore.checkPassword(ctrl.text)) {
          Navigator.pop(ctx, true);
        } else {
          setState(() => err = '密码不正确');
        }
      }

      return AlertDialog(
        title: const Text('输入服务器配置密码'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          autofocus: true,
          onSubmitted: (_) => submit(),
          decoration: InputDecoration(labelText: '密码', errorText: err),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          TextButton(onPressed: submit, child: const Text('确定')),
        ],
      );
    }),
  );
}

Future<bool?> _createPassword(BuildContext context, {required String title}) {
  final a = TextEditingController();
  final b = TextEditingController();
  String? err;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      Future<void> submit() async {
        if (a.text.length < 4) {
          setState(() => err = '至少 4 位');
          return;
        }
        if (a.text != b.text) {
          setState(() => err = '两次输入不一致');
          return;
        }
        await UuServerStore.setPassword(a.text);
        if (ctx.mounted) Navigator.pop(ctx, true);
      }

      return AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('切换或修改服务器配置时需要输入此密码。密码只在本机保存哈希值。',
              style: TextStyle(fontSize: 13)),
          TextField(
              controller: a,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(labelText: '新密码')),
          TextField(
              controller: b,
              obscureText: true,
              onSubmitted: (_) => submit(),
              decoration: InputDecoration(labelText: '再输入一次', errorText: err)),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          TextButton(onPressed: submit, child: const Text('确定')),
        ],
      );
    }),
  );
}

class UuServerProfilesPage extends StatefulWidget {
  const UuServerProfilesPage({Key? key}) : super(key: key);
  @override
  State<UuServerProfilesPage> createState() => _UuServerProfilesPageState();
}

class _UuServerProfilesPageState extends State<UuServerProfilesPage> {
  List<UuServerProfile> _list = [];
  ServerConfig _current = ServerConfig();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final cur = await _currentConfig();
    if (!mounted) return;
    setState(() {
      _list = UuServerStore.load();
      _current = cur;
    });
  }

  Future<void> _apply(ServerConfig c, String label) async {
    setState(() => _busy = true);
    final ok = await setServerConfig(null, null, c);
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(ok ? '已切换到：$label' : '切换失败');
    await _reload();
  }

  Future<void> _edit({UuServerProfile? p, int? index}) async {
    final name = TextEditingController(text: p?.name ?? '');
    final id = TextEditingController(text: p?.idServer ?? '');
    final relay = TextEditingController(text: p?.relayServer ?? '');
    final key = TextEditingController(text: p?.key ?? '');
    final api = TextEditingController(text: p?.apiServer ?? '');
    String? err;
    final saved = await showDialog<UuServerProfile>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
        Widget f(String label, TextEditingController c, {String? hint}) =>
            TextField(
                controller: c,
                decoration: InputDecoration(labelText: label, hintText: hint));
        return AlertDialog(
          title: Text(p == null ? '添加服务器配置' : '编辑服务器配置'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              f('名称', name, hint: '例如：家里 / 日本'),
              f('ID 服务器', id, hint: 'host[:21116]'),
              f('中继服务器', relay, hint: 'host[:21117]，可留空'),
              f('Key（公钥）', key),
              f('API 服务器', api, hint: '可留空'),
              if (err != null)
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(err!, style: const TextStyle(color: Colors.red))),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            TextButton(
                onPressed: () {
                  final n = name.text.trim();
                  if (n.isEmpty) {
                    setState(() => err = '请填写名称');
                    return;
                  }
                  final a = api.text.trim();
                  if (a.isNotEmpty &&
                      !a.startsWith('http://') &&
                      !a.startsWith('https://')) {
                    setState(() => err = 'API 服务器需以 http:// 或 https:// 开头');
                    return;
                  }
                  Navigator.pop(
                      ctx,
                      UuServerProfile(
                          name: n,
                          idServer: id.text.trim(),
                          relayServer: relay.text.trim(),
                          key: key.text.trim(),
                          apiServer: a));
                },
                child: const Text('保存')),
          ],
        );
      }),
    );
    if (saved == null) return;
    final wasActive = p != null && p.matches(_current);
    if (index == null) {
      _list.add(saved);
    } else {
      _list[index] = saved;
    }
    await UuServerStore.save(_list);
    if (wasActive) {
      await _apply(_toConfig(saved), saved.name);
    } else {
      await _reload();
    }
  }

  ServerConfig _toConfig(UuServerProfile p) => ServerConfig(
      idServer: p.idServer,
      relayServer: p.relayServer,
      apiServer: p.apiServer,
      key: p.key);

  Future<void> _delete(int i) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('删除「${_list[i].name}」？'),
        content: const Text('只删除保存的配置，不会改变当前正在使用的服务器。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('删除', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (yes != true) return;
    _list.removeAt(i);
    await UuServerStore.save(_list);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final usingDefault = _current.idServer.isEmpty;
    return Scaffold(
      appBar: AppBar(
        title: const Text('服务器配置'),
        actions: [
          PopupMenuButton<int>(
            onSelected: (v) async {
              if (v == 0) {
                final ok = await _createPassword(context, title: '修改服务器配置密码');
                if (ok == true) showToast('密码已修改');
              } else if (v == 1) {
                await _apply(ServerConfig(), 'RustDesk 默认服务器');
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 0, child: Text('修改密码')),
              PopupMenuItem(value: 1, child: Text('清空，改用 RustDesk 默认服务器')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _busy ? null : () => _edit(),
        child: const Icon(Icons.add),
      ),
      body: Column(children: [
        if (_busy) const LinearProgressIndicator(),
        ListTile(
          leading: const Icon(Icons.cloud_done),
          title: const Text('当前使用'),
          subtitle: Text(usingDefault
              ? 'RustDesk 默认服务器（未填写）'
              : 'ID：${_current.idServer}\n中继：${_current.relayServer.isEmpty ? '（自动）' : _current.relayServer}'),
        ),
        const Divider(height: 1),
        Expanded(
          child: _list.isEmpty
              ? const Center(
                  child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('还没有保存的服务器。点右下角 + 添加。\n连接时默认先尝试 P2P 直连，失败再走中继。',
                      textAlign: TextAlign.center),
                ))
              : ListView.builder(
                  itemCount: _list.length,
                  itemBuilder: (ctx, i) {
                    final p = _list[i];
                    final active = p.matches(_current);
                    return ListTile(
                      leading: Icon(
                          active
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          color: active ? Colors.green : null),
                      title: Text(p.name),
                      subtitle: Text(
                          '${p.idServer.isEmpty ? '（ID 服务器未填）' : p.idServer}'
                          '${p.relayServer.isEmpty ? '' : '  ·  中继 ${p.relayServer}'}'),
                      onTap: _busy || active
                          ? null
                          : () => _apply(_toConfig(p), p.name),
                      trailing: PopupMenuButton<int>(
                        onSelected: (v) {
                          if (v == 0) _edit(p: p, index: i);
                          if (v == 1) _delete(i);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 0, child: Text('编辑')),
                          PopupMenuItem(value: 1, child: Text('删除')),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
