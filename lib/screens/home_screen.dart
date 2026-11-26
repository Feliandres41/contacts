import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/contacts_api.dart';
import 'contact_form_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onThemeChanged});

  final ValueChanged<ThemeMode> onThemeChanged;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _query = '';

  List<Map<String, dynamic>> _filtered(List<Map<String, dynamic>> contacts) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return contacts;
    return contacts.where((contact) {
      return '${contact['name'] ?? ''} ${contact['email'] ?? ''} ${contact['number'] ?? ''}'
          .toLowerCase()
          .contains(query);
    }).toList();
  }

  Widget _contactAvatar(Map<String, dynamic> contact) {
    final name = contact['name']?.toString() ?? '';
    final initial = name.isEmpty ? '?' : name[0].toUpperCase();
    final imageUrl = contact['url']?.toString();
    final uri = imageUrl == null ? null : Uri.tryParse(imageUrl);

    if (imageUrl == null ||
        uri == null ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.host.isEmpty) {
      return CircleAvatar(child: Text(initial));
    }

    return CircleAvatar(
      child: ClipOval(
        child: Image.network(
          imageUrl,
          width: 40,
          height: 40,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              Center(child: Text(initial)),
        ),
      ),
    );
  }

  // Pide confirmación antes de cerrar la sesión.
  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Deseas cerrar tu sesión en Agendo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await context.read<ContactsApi>().logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
  }

  // Elimina el contacto solo después de confirmar la acción.
  Future<void> _delete(Map<String, dynamic> contact) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar contacto'),
        content: Text(
          '¿Eliminar a ${contact['name']}? Podrás deshacerlo durante unos segundos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await context.read<ContactsApi>().deleteContact(
      contact['id'].toString(),
    );
    if (!mounted) return;
    if (!result.success) {
      _showMessage(result.message ?? 'No fue posible eliminar el contacto');
      return;
    }
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Contacto eliminado'),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () async {
            final restore = await context.read<ContactsApi>().restoreContact(
              contact,
            );
            if (!mounted) return;
            _showMessage(
              restore.success
                  ? 'Contacto restaurado exitosamente'
                  : restore.message ?? 'No fue posible restaurar el contacto',
            );
          },
        ),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // Recarga la lista y muestra el motivo si el servidor no responde.
  Future<void> _refreshContacts() async {
    final result = await context.read<ContactsApi>().getContacts();
    if (!result.success && mounted) {
      _showMessage(result.message ?? 'No fue posible actualizar');
    }
  }

  // Muestra los datos y acciones disponibles para el contacto seleccionado.
  Future<void> _openDetail(Map<String, dynamic> contact) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                contact['name']?.toString() ?? '',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              if (contact['email'] != null)
                _DetailAction(
                  icon: Icons.email_outlined,
                  label: 'Correo',
                  value: contact['email'].toString(),
                  onTap: () => _launch('mailto:${contact['email']}'),
                ),
              if (contact['number'] != null)
                _DetailAction(
                  icon: Icons.phone_outlined,
                  label: 'Número',
                  value: contact['number'].toString(),
                  onTap: () => _launch('tel:${contact['number']}'),
                ),
              if (contact['residence'] != null &&
                  contact['residence'].toString().isNotEmpty)
                _DetailAction(
                  icon: Icons.location_on_outlined,
                  label: 'Residencia',
                  value: contact['residence'].toString(),
                ),
              if (contact['url'] != null &&
                  contact['url'].toString().isNotEmpty)
                _DetailAction(
                  icon: Icons.link,
                  label: 'URL',
                  value: contact['url'].toString(),
                  onTap: () => _launch(contact['url'].toString()),
                ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ContactFormScreen(contact: contact),
                        ),
                      );
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Editar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _launch(String uri) async {
    final launched = await launchUrl(
      Uri.parse(uri),
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      _showMessage('No fue posible abrir la aplicación');
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = context.watch<ContactsApi>();
    final filtered = _filtered(api.contacts);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis contactos'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Perfil y opciones',
            onSelected: (value) {
              if (value == 'logout') _logout();
              if (value == 'light') widget.onThemeChanged(ThemeMode.light);
              if (value == 'dark') widget.onThemeChanged(ThemeMode.dark);
              if (value == 'system') widget.onThemeChanged(ThemeMode.system);
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(api.user?['name']?.toString() ?? ''),
                    Text(
                      api.user?['email']?.toString() ?? '',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'light', child: Text('Tema claro')),
              const PopupMenuItem(value: 'dark', child: Text('Tema oscuro')),
              // const PopupMenuItem(
              //   value: 'system',
              //   child: Text('Tema del sistema'),
              // ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout),
                    SizedBox(width: 8),
                    Text('Cerrar sesión'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                hintText: 'Buscar por nombre, correo o número',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshContacts,
              child: api.isLoading && api.contacts.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                  ? ListView(
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.55,
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.contacts_outlined, size: 64),
                                const SizedBox(height: 12),
                                Text(
                                  api.errorMessage ??
                                      (_query.isEmpty
                                          ? 'No hay contactos registrados'
                                          : 'No se encontraron contactos'),
                                ),
                                if (_query.isEmpty &&
                                    api.errorMessage != null) ...[
                                  const SizedBox(height: 12),
                                  FilledButton.icon(
                                    onPressed: api.isLoading
                                        ? null
                                        : _refreshContacts,
                                    icon: const Icon(Icons.refresh),
                                    label: const Text('Reintentar'),
                                  ),
                                ] else if (_query.isEmpty) ...[
                                  const SizedBox(height: 12),
                                  FilledButton.icon(
                                    onPressed: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const ContactFormScreen(),
                                      ),
                                    ),
                                    icon: const Icon(Icons.person_add),
                                    label: const Text('Añadir contacto'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final contact = filtered[index];
                        return ListTile(
                          onTap: () => _openDetail(contact),
                          leading: _contactAvatar(contact),
                          title: Text(contact['name']?.toString() ?? ''),
                          subtitle: Text(contact['number']?.toString() ?? ''),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Editar',
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ContactFormScreen(contact: contact),
                                  ),
                                ),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: 'Eliminar',
                                onPressed: () => _delete(contact),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
      floatingActionButton: FilterChip(
        avatar: const Icon(Icons.person_add, size: 18),
        label: const Text('Añadir'),
        selected: false,
        onSelected: (_) => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ContactFormScreen()),
        ),
      ),
    );
  }
}

class _DetailAction extends StatelessWidget {
  const _DetailAction({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Theme.of(context).textTheme.labelMedium),
                  Text(value),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
