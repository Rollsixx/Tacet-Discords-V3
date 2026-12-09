import 'package:flutter/material.dart';

class TacetDestination {
  const TacetDestination(this.path, this.label, this.compactLabel, this.icon);
  final String path;
  final String label;
  final String compactLabel;
  final IconData icon;
}

const publicDestinations = [
  TacetDestination('/', 'Home', 'Home', Icons.home_outlined),
  TacetDestination('/import', 'Import', 'Import', Icons.file_upload_outlined),
  TacetDestination('/profiles', 'Profiles', 'Profiles', Icons.person_search_outlined),
  TacetDestination('/leaderboards', 'Leaderboards', 'Ranks', Icons.leaderboard_outlined),
  TacetDestination('/hall-of-fame', 'Hall of Fame', 'Fame', Icons.emoji_events_outlined),
];

class RouteContent {
  const RouteContent(this.eyebrow, this.title, this.description, this.phase);
  final String eyebrow;
  final String title;
  final String description;
  final String phase;
}

const routeContent = <String, RouteContent>{
  '/import': RouteContent('Build import', 'Import your build', 'Import a Wuthering Waves screenshot for Echo recognition and verification.', '09–11'),
  '/profiles': RouteContent('Player directory', 'Player profiles', 'Explore player profiles and submitted Resonator builds.', '06'),
  '/leaderboards': RouteContent('Community rankings', 'Leaderboards', 'Browse verified builds ranked by the authoritative scoring engine.', '07'),
  '/hall-of-fame': RouteContent('Community events', 'Hall of Fame', 'Tournament results, participant records and published medals.', '08 / 13'),
  '/BlackShores': RouteContent('Protected workspace', 'BlackShores', 'Staff moderation and administration. No protected data is loaded by this shell.', '12'),
  '/BlackShores/hall-of-fame': RouteContent('Protected workspace', 'Hall of Fame administration', 'Tournament administration requires authorized staff access.', '12–13'),
  '/BlackShores/staff': RouteContent('Protected workspace', 'Staff management', 'Staff and permissions will be managed using the existing server authorization.', '12'),
  '/BlackShores/hof-components-preview': RouteContent('Development workspace', 'Hall of Fame components', 'Reserved development route; no administrative actions are exposed.', '13'),
  '/changelog': RouteContent('Site', 'Changelog', 'Original release history will be migrated in the feature-parity phase.', '13'),
  '/privacy': RouteContent('Site', 'Privacy', 'The existing privacy policy remains on the original website. This shell is not a replacement policy.', '13'),
  '/terms': RouteContent('Site', 'Terms', 'The existing terms remain on the original website. This shell is not a replacement agreement.', '13'),
  '/submission-status': RouteContent('Build import', 'Check submission status', 'Track a submission using the original server-side status workflow.', '11'),
};
