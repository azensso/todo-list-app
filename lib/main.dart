import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const ProviderScope(child: TodoApp()));
}

class Todo {
  const Todo({required this.id, required this.title, required this.description, this.isDone = false});

  final String id;
  final String title;
  final String description;
  final bool isDone;

  Todo copyWith({String? title, String? description, bool? isDone}) => Todo(
        id: id,
        title: title ?? this.title,
        description: description ?? this.description,
        isDone: isDone ?? this.isDone,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'isDone': isDone,
      };

  factory Todo.fromJson(Map<String, dynamic> json) => Todo(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String,
        isDone: json['isDone'] as bool,
      );
}

class TodoNotifier extends StateNotifier<List<Todo>> {
  TodoNotifier() : super(const []) {
    _load();
  }

  static const _storageKey = 'todos';

  Future<void> _load() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_storageKey);
    if (encoded == null) return;
    final data = jsonDecode(encoded) as List<dynamic>;
    state = data.map((item) => Todo.fromJson(item as Map<String, dynamic>)).toList();
  }

  Future<void> _save() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _storageKey,
      jsonEncode(state.map((todo) => todo.toJson()).toList()),
    );
  }

  Future<void> add(String title, String description) async {
    state = [
      ...state,
      Todo(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: title,
        description: description,
      ),
    ];
    await _save();
  }

  Future<void> update(String id, String title, String description) async {
    state = [
      for (final todo in state)
        if (todo.id == id)
          todo.copyWith(title: title, description: description)
        else
          todo,
    ];
    await _save();
  }

  Future<void> toggle(String id) async {
    state = [
      for (final todo in state)
        if (todo.id == id)
          todo.copyWith(isDone: !todo.isDone)
        else
          todo,
    ];
    await _save();
  }

  Future<void> remove(String id) async {
    state = state.where((todo) => todo.id != id).toList();
    await _save();
  }
}

final todosProvider = StateNotifierProvider<TodoNotifier, List<Todo>>(
  (ref) => TodoNotifier(),
);

class TodoApp extends ConsumerWidget {
  const TodoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const TodoListPage()),
        GoRoute(path: '/task', builder: (_, _) => const TaskFormPage()),
        GoRoute(
          path: '/task/:id',
          builder: (_, state) => TaskFormPage(id: state.pathParameters['id']),
        ),
      ],
    );
    return MaterialApp.router(
      title: 'My Tasks',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4F6456)),
        scaffoldBackgroundColor: const Color(0xFFF5F7F2),
      ),
      routerConfig: router,
    );
  }
}

class TodoListPage extends ConsumerStatefulWidget {
  const TodoListPage({super.key});

  @override
  ConsumerState<TodoListPage> createState() => _TodoListPageState();
}

class _TodoListPageState extends ConsumerState<TodoListPage> {
  String _search = '';
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final todos = ref.watch(todosProvider);
    final visible = todos.where((todo) {
      final matchesSearch =
          '${todo.title} ${todo.description}'.toLowerCase().contains(_search);
      final matchesFilter = _filter == 'All' ||
          (_filter == 'Active' && !todo.isDone) ||
          (_filter == 'Done' && todo.isDone);
      return matchesSearch && matchesFilter;
    }).toList();
    final doneCount = todos.where((todo) => todo.isDone).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Tasks', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: Text('$doneCount of ${todos.length} done')),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: TextField(
                onChanged: (value) => setState(() => _search = value.toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'Search tasks',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'All', label: Text('All')),
                ButtonSegment(value: 'Active', label: Text('Active')),
                ButtonSegment(value: 'Done', label: Text('Done')),
              ],
              selected: {_filter},
              showSelectedIcon: false,
              onSelectionChanged: (value) => setState(() => _filter = value.first),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: visible.isEmpty
                  ? const Center(child: Text('No tasks to show'))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
                      itemCount: visible.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final todo = visible[index];
                        return Card(
                          margin: EdgeInsets.zero,
                          child: ListTile(
                            key: Key('todo-${todo.id}'),
                            leading: Checkbox(
                              value: todo.isDone,
                              onChanged: (_) =>
                                  ref.read(todosProvider.notifier).toggle(todo.id),
                            ),
                            title: Text(
                              todo.title,
                              style: TextStyle(
                                decoration:
                                    todo.isDone ? TextDecoration.lineThrough : null,
                              ),
                            ),
                            subtitle:
                                todo.description.isEmpty ? null : Text(todo.description),
                            onTap: () => context.push('/task/${todo.id}'),
                            trailing: IconButton(
                              tooltip: 'Delete task',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () =>
                                  ref.read(todosProvider.notifier).remove(todo.id),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/task'),
        icon: const Icon(Icons.add),
        label: const Text('Add task'),
      ),
    );
  }
}

class TaskFormPage extends ConsumerStatefulWidget {
  const TaskFormPage({super.key, this.id});

  final String? id;

  @override
  ConsumerState<TaskFormPage> createState() => _TaskFormPageState();
}

class _TaskFormPageState extends ConsumerState<TaskFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.id != null) {
      for (final todo in ref.read(todosProvider)) {
        if (todo.id == widget.id) {
          _titleController.text = todo.title;
          _descriptionController.text = todo.description;
          break;
        }
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final notifier = ref.read(todosProvider.notifier);
    if (widget.id == null) {
      await notifier.add(_titleController.text.trim(), _descriptionController.text.trim());
    } else {
      await notifier.update(
        widget.id!,
        _titleController.text.trim(),
        _descriptionController.text.trim(),
      );
    }

    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.id != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEditing ? 'Edit task' : 'New task')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                key: const Key('title-field'),
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Please enter a title'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('description-field'),
                controller: _descriptionController,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                key: const Key('save-task'),
                onPressed: _save,
                icon: const Icon(Icons.check),
                label: Text(isEditing ? 'Save changes' : 'Create task'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
