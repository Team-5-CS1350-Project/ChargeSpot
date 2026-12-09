import 'package:material_ui/material_ui.dart';
import '../data/models.dart';
import '../services/user_admin_service.dart';
import 'ui_helpers.dart';

class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final _service = UserAdminService();
  final _search = TextEditingController();
  String _status = 'All';
  late Future<List<UserRecord>> _drivers = _load();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<UserRecord>> _load() => _service.searchDrivers(
    query: _search.text,
    status: _status == 'All' ? null : _status,
  );

  void _reload() => setState(() => _drivers = _load());

  Future<void> _suspend(UserRecord u) async {
    final ok = await confirmDialog(
      context,
      'Suspend Driver?',
      body: 'Suspend ${u.fullName} (${u.email})? They will not be able to sign in.',
      action: 'Suspend',
    );
    if (ok && mounted && await runAction(context, () => _service.suspendDriver(u.id), ok: '${u.fullName} suspended.')) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      pageHeader(context, 'Driver Accounts', onRefresh: _reload),
      const SizedBox(height: 12),
      Wrap(spacing: 12, runSpacing: 12, children: [
        SizedBox(
          width: 320,
          child: TextField(
            controller: _search,
            onSubmitted: (_) => _reload(),
            decoration: InputDecoration(
              hintText: 'Search name, email, or phone...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(onPressed: _reload, icon: const Icon(Icons.arrow_forward)),
            ),
          ),
        ),
        SizedBox(
          width: 200,
          child: stringDropdown('Account Status', _status, const ['All', 'Active', 'Suspended', 'Deactivated'], (v) {
            _status = v;
            _reload();
          }),
        ),
      ]),
      const SizedBox(height: 16),
      Expanded(
        child: LoadView(
          future: _drivers,
          onRetry: _reload,
          builder: (list) {
            if (list.isEmpty) return const Center(child: Text('No driver accounts found.'));
            return SingleChildScrollView(
              child: simpleTable(
                const ['Name', 'Email', 'Phone', 'Joined', 'Status', 'Action'],
                [
                  for (final u in list) [
                    Text(u.fullName),
                    Text(u.email),
                    Text(u.phone ?? '-'),
                    Text(formatDate(u.createdAt)),
                    StatusBadge(u.accountStatus),
                    u.accountStatus == 'Active'
                        ? OutlinedButton(onPressed: () => _suspend(u), child: const Text('Suspend'))
                        : FilledButton(
                            onPressed: () async {
                              if (await runAction(context, () => _service.reactivateDriver(u.id), ok: '${u.fullName} reactivated.')) _reload();
                            },
                            child: const Text('Reactivate'),
                          ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    ]),
  );
}
