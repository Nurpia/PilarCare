import 'package:flutter/material.dart';

const Color primaryColor = Color(0xFF078F7A);
const Color backgroundColor = Color(0xFFF0F8F7);

// ==================================
// HEADING
// ==================================

class Heading extends StatelessWidget {
  final String title;
  final String subtitle;

  const Heading(this.title, {super.key, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Color(0xFF252525),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 14, color: Colors.grey),
        ),
      ],
    );
  }
}

// ==================================
// METRIC
// ==================================

class Metric extends StatelessWidget {
  final String title;
  final String value;
  final String detail;
  final IconData? icon;

  const Metric({
    super.key,
    required this.title,
    required this.value,
    required this.detail,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (icon != null) Icon(icon, color: primaryColor, size: 18),
              ],
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF252525),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              detail,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================================
// PANEL
// ==================================

class Panel extends StatelessWidget {
  final String title;
  final Widget child;

  const Panel({super.key, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

// ==================================
// ADMIN CRUD PAGE
// ==================================

class AdminCrudPage extends StatefulWidget {
  final String title;
  final String subtitle;
  final List<String> fields;
  final List<Map<String, String>> initialData;

  const AdminCrudPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.fields,
    required this.initialData,
  });

  @override
  State<AdminCrudPage> createState() => _AdminCrudPageState();
}

class _AdminCrudPageState extends State<AdminCrudPage> {
  late List<Map<String, String>> data;

  @override
  void initState() {
    super.initState();
    data = widget.initialData.map((e) => Map<String, String>.from(e)).toList();
  }

  void showForm({int? index}) {
    final controllers = widget.fields.map((field) {
      return TextEditingController(
        text: index == null ? '' : data[index][field] ?? '',
      );
    }).toList();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(index == null ? 'Tambah Data' : 'Edit Data'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(widget.fields.length, (i) {
              return TextField(
                controller: controllers[i],
                decoration: InputDecoration(labelText: widget.fields[i]),
              );
            }),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              final item = <String, String>{};

              for (int i = 0; i < widget.fields.length; i++) {
                item[widget.fields[i]] = controllers[i].text;
              }

              setState(() {
                if (index == null) {
                  data.add(item);
                } else {
                  data[index] = item;
                }
              });

              Navigator.pop(dialogContext);

              for (final c in controllers) {
                c.dispose();
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: Colors.white,
        foregroundColor: primaryColor,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.subtitle),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => showForm(),
            icon: const Icon(Icons.add),
            label: const Text('Tambah Data'),
          ),
          const SizedBox(height: 12),
          ...data.asMap().entries.map((entry) {
            final index = entry.key;
            final item = entry.value;

            return Card(
              color: Colors.white,
              child: ListTile(
                title: Text(item.values.first),
                subtitle: Text(
                  item.entries.map((e) => '${e.key}: ${e.value}').join('\n'),
                ),
                isThreeLine: true,
                trailing: PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') {
                      showForm(index: index);
                    } else {
                      setState(() => data.removeAt(index));
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Hapus')),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
