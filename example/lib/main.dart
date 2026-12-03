import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_review/widgetbook_review.dart';

final _reviewNotesStore = ReviewNotesStore();

final _lightTheme = ThemeData.light(useMaterial3: true);
final _darkTheme = ThemeData.dark(useMaterial3: true);

class _DemoArgs extends StoryArgs<Widget> {
  @override
  List<Arg> get list => const [];
}

class _DemoStory extends Story<Widget, _DemoArgs> {
  _DemoStory({
    required super.name,
    required super.args,
    required super.builder,
  });
}

class SignInCard extends StatelessWidget {
  const SignInCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Card(
          margin: const EdgeInsets.all(16),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Welcome back',
                  style: textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Sign in to continue to your workspace.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                const TextField(
                  decoration: InputDecoration(
                    labelText: 'Email',
                    hintText: 'alex@example.com',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 14),
                const TextField(
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {},
                    child: const Text('Forgot password?'),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () {},
                  child: const Text('Sign In'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Card(
          margin: const EdgeInsets.all(16),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: colorScheme.primaryContainer,
                      foregroundColor: colorScheme.onPrimaryContainer,
                      child: const Icon(Icons.insights_outlined),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Weekly Summary',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Updated 5 minutes ago',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: const [
                    Chip(
                      avatar: Icon(Icons.trending_up, size: 18),
                      label: Text('Revenue +14%'),
                    ),
                    Chip(
                      avatar: Icon(Icons.people_outline, size: 18),
                      label: Text('1,280 Active'),
                    ),
                    Chip(
                      avatar: Icon(Icons.check_circle_outline, size: 18),
                      label: Text('99.4% Uptime'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton(
                    onPressed: () {},
                    child: const Text('View Details'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ActionButtons extends StatelessWidget {
  const ActionButtons({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            FilledButton(
              onPressed: () {},
              child: const Text('Primary'),
            ),
            OutlinedButton(
              onPressed: () {},
              child: const Text('Secondary'),
            ),
            TextButton(
              onPressed: () {},
              child: const Text('Tertiary'),
            ),
          ],
        ),
      ),
    );
  }
}

final demoComponents = <Component>[
  Component<Widget, StoryArgs<Widget>>(
    name: 'SignInCard',
    path: 'screens/auth',
    stories: [
      _DemoStory(
        name: 'Default',
        args: _DemoArgs(),
        builder: (context, args) => const SignInCard(),
      ),
    ],
  ),
  Component<Widget, StoryArgs<Widget>>(
    name: 'SummaryCard',
    path: 'screens/dashboard',
    stories: [
      _DemoStory(
        name: 'Default',
        args: _DemoArgs(),
        builder: (context, args) => const SummaryCard(),
      ),
    ],
  ),
  Component<Widget, StoryArgs<Widget>>(
    name: 'ActionButtons',
    path: 'catalog/buttons',
    stories: [
      _DemoStory(
        name: 'Variants',
        args: _DemoArgs(),
        builder: (context, args) => const ActionButtons(),
      ),
    ],
  ),
];

final config = Config(
  components: demoComponents,
  appBuilder: materialAppBuilder,
  home: ScrollGalleryPage(
    components: demoComponents,
    store: _reviewNotesStore,
    lightTheme: _lightTheme,
    darkTheme: _darkTheme,
  ),
  addons: [
    ReviewNotesAddon(store: _reviewNotesStore),
    ScrollModeAddon(),
    MaterialThemeAddon({
      'Light': _lightTheme,
      'Dark': _darkTheme,
    }),
    DualThemeAddon(
      lightTheme: _lightTheme,
      darkTheme: _darkTheme,
    ),
    ViewportAddon([
      IosViewports.iPhone12ProMax,
      AndroidViewports.samsungGalaxyS20,
      Viewports.none,
    ]),
    LocaleAddon(
      const [Locale('en')],
      GlobalMaterialLocalizations.delegates,
    ),
    TextScaleAddon(),
    AlignmentAddon(),
  ],
);

void main() {
  runWidgetbook(config);
}
