// ignore_for_file: use_build_context_synchronously
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_model.dart';
import '../providers/providers.dart';
import '../models/call_state.dart';
import 'call_screen.dart';

class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});

  @override
  ConsumerState<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends ConsumerState<ContactsScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setOnline();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _setOffline();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _setOnline();
    } else if (state == AppLifecycleState.paused) {
      _setOffline();
    }
  }

  void _setOnline() {
    try {
      if (mounted) {
        ref.read(userPresenceProvider).setOnline();
      }
    } catch (e) {
      debugPrint('Error setting online: $e');
    }
  }

  void _setOffline() {
    try {
      if (mounted) {
        ref.read(userPresenceProvider).setOffline();
      }
    } catch (e) {
      debugPrint('Error setting offline: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final onlineUsersAsync = ref.watch(onlineUsersProvider);
    final callState = ref.watch(callStateProvider);
    final currentUserAsync = ref.watch(currentUserProvider);

    // Navigate to call screen when call state changes
    ref.listen<CallState>(callStateProvider, (previous, next) {
      if (next.status == CallStatus.incoming || 
          next.status == CallStatus.inCall ||
          next.status == CallStatus.ringing) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const CallScreen(),
          ),
        );
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Family Intercom'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: () => _showProfileDialog(context),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(onlineUsersProvider),
          ),
        ],
      ),
      body: Column(
        children: [
          // Current User Info
          currentUserAsync.when(
            data: (userData) => Container(
              padding: const EdgeInsets.all(16),
              color: Colors.blue.shade50,
              child: Row(
                children: [
                  const Icon(Icons.account_circle, size: 40),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userData['username'] ?? 'Unknown',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        userData['tailscale_ip'] ?? 'No IP',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    width: 12,
                    height: 12,
                    decoration: const BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
            loading: () => const LinearProgressIndicator(),
            error: (error, stackTrace) => const SizedBox.shrink(),
          ),

          // Online Users List
          Expanded(
            child: onlineUsersAsync.when(
              data: (users) {
                if (users.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.people_outline, size: 64, color: Colors.grey),
                        SizedBox(height: 16),
                        Text(
                          'No family members online',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: users.length,
                  itemBuilder: (context, index) {
                    final user = users[index];
                    return _buildContactTile(context, user, callState);
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, size: 64, color: Colors.red),
                    const SizedBox(height: 16),
                    Text('Error: $error'),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => ref.invalidate(onlineUsersProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactTile(BuildContext context, UserModel user, CallState callState) {
    final isCallActive = callState.status != CallStatus.idle;
    final isThisUserInCall = callState.remoteUser == user.username;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: Colors.blue,
        child: Text(
          user.username[0].toUpperCase(),
          style: const TextStyle(color: Colors.white),
        ),
      ),
      title: Text(
        user.username,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(user.tailscaleIp),
      trailing: isThisUserInCall
          ? Chip(
              label: Text(_getCallStatusText(callState.status)),
              backgroundColor: _getCallStatusColor(callState.status),
            )
          : IconButton(
              icon: const Icon(Icons.call),
              color: isCallActive ? Colors.grey : Colors.green,
              onPressed: isCallActive
                  ? null
                  : () => _initiateCall(user.username),
            ),
    );
  }

  String _getCallStatusText(CallStatus status) {
    switch (status) {
      case CallStatus.outgoing:
        return 'Calling...';
      case CallStatus.ringing:
        return 'Ringing...';
      case CallStatus.incoming:
        return 'Incoming';
      case CallStatus.inCall:
        return 'In Call';
      default:
        return '';
    }
  }

  Color _getCallStatusColor(CallStatus status) {
    switch (status) {
      case CallStatus.outgoing:
      case CallStatus.ringing:
        return Colors.orange.shade100;
      case CallStatus.incoming:
        return Colors.blue.shade100;
      case CallStatus.inCall:
        return Colors.green.shade100;
      default:
        return Colors.grey.shade100;
    }
  }

  void _initiateCall(String targetUser) async {
    if (!mounted) return;
    try {
      await ref.read(callStateProvider.notifier).startCall(targetUser);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to start call: $e')),
        );
      }
    }
  }

  void _showProfileDialog(BuildContext context) async {
    final storage = await ref.read(localStorageProvider.future);
    final usernameController = TextEditingController(text: storage.getUsername());
    final ipController = TextEditingController(text: storage.getTailscaleIp());

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Profile Settings'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: usernameController,
              decoration: const InputDecoration(
                labelText: 'Username',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ipController,
              decoration: const InputDecoration(
                labelText: 'Tailscale IP',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await storage.setUsername(usernameController.text);
              await storage.setTailscaleIp(ipController.text);
              ref.invalidate(currentUserProvider);
              ref.invalidate(signalingServiceProvider);
              if (context.mounted) {
                Navigator.pop(context);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
