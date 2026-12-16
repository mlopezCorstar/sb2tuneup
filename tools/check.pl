#!/usr/bin/perl
# Checks the built site: local links/images/anchors resolve, and page wording matches the source.
# Usage: perl check.pl <source dir> <site dir>
use strict; use warnings; use File::Find;
my ($SRC, $SITE) = @ARGV;
sub slurp { my $f = shift; open my $h, '<:raw', $f or die "$f: $!"; local $/; my $s = <$h>; close $h; $s }
# The firm was renamed from SB2 Consultants to SB2 Advisors and its email addresses moved to @sb2advisors.com; the source copy may still use the old ones.
my $OLD_NAME = qr{(SB(?:\s|&nbsp;|<[^>]*>)*2(?:\s|&nbsp;|<[^>]*>)*)[Cc]onsultants};
sub firm_name { my $s = shift; $s =~ s{$OLD_NAME}{${1}Advisors}g; $s =~ s{\@sb2consultants\.com}{\@sb2advisors.com}gi; $s }

my @files;
find(sub { push @files, $File::Find::name if /\.html$/ && $File::Find::name !~ m{/\.git/} }, $SITE);
my ($bad, $n) = (0, 0);
my %ids;
for my $f (@files) { my $h = slurp($f); $ids{$f} = { map { $_ => 1 } $h =~ /\sid="([^"]+)"/g } }
for my $f (@files) {
  next if $f =~ /404\.html$/;
  my $h = slurp($f);
  my ($dir) = $f =~ m{^(.*)/};
  # duplicate ids
  my %seen; $seen{$_}++ for $h =~ /\sid="([^"]+)"/g;
  for (grep { $seen{$_} > 1 } keys %seen) { print "DUP ID $f #$_\n"; $bad++ }
  # images need alt
  for my $img ($h =~ /(<img\b[^>]*>)/g) { unless ($img =~ /\balt="/) { print "NO ALT $f $img\n"; $bad++ } }
  for my $u ($h =~ /\s(?:href|src)="([^"]*)"/g) {
    $n++;
    next if $u =~ m{^(https?:|mailto:|tel:)};
    $u =~ s/&amp;/&/g;
    my ($path, $frag) = split /#/, $u, 2;
    my $target;
    if ($path eq '') { $target = $f }
    else {
      $target = "$dir/$path";
      $target .= 'index.html' if $target =~ m{/$};
      1 while $target =~ s{/[^/]+/\.\./}{/};
      $target =~ s{/\./}{/}g;
    }
    if (!-f $target) { print "BROKEN $f -> $u\n"; $bad++; next }
    if (defined $frag && $frag ne '' && $target =~ /\.html$/ && !$ids{$target}{$frag}) { print "BAD ANCHOR $f -> $u\n"; $bad++ }
  }
  # old firm name left in the page
  while ($h =~ /($OLD_NAME)/g) { print "OLD NAME $f: $1\n"; $bad++ }
  # absolute links to own site or root-relative paths
  for my $u ($h =~ /\s(?:href|src)="(\/[^"]*)"/g) { print "ROOT-RELATIVE $f -> $u\n"; $bad++ }
}
print "Checked $n references in ", scalar(@files), " files; problems: $bad\n";

# ---------- wording ----------
sub words {
  my $s = shift;
  $s =~ s/<(script|style)\b.*?<\/\1>//sg;
  $s =~ s/<[^>]+>/ /g;
  $s =~ s/&nbsp;|\xC2\xA0/ /g;
  $s =~ s/&#8217;|\xE2\x80\x99|&#8216;|\xE2\x80\x98|&#039;|&#39;/'/g;
  $s =~ s/&#8220;|&#8221;|\xE2\x80\x9C|\xE2\x80\x9D|&quot;/"/g;
  $s =~ s/&#8211;|\xE2\x80\x93/-/g; $s =~ s/&#8212;|\xE2\x80\x94/--/g;
  $s =~ s/&#8230;|\xE2\x80\xA6/.../g;
  $s =~ s/&amp;/&/g;
  $s =~ s/\xC3\xAF\xC2\xBF\xC2\xBD//g;
  my @w = grep { length } map { my $x = lc $_; $x =~ s/^[^a-z0-9\$%]+|[^a-z0-9%]+$//g; $x } split /\s+/, $s;
  return @w;
}
my $wbad = 0;
for my $f (@files) {
  next if $f =~ /404\.html$/;
  my $rel = $f; $rel =~ s{^\Q$SITE\E/}{};
  next unless -f "$SRC/$rel";
  my $o = firm_name(slurp("$SRC/$rel")); my $nh = slurp($f);
  my ($oc, $nc);
  if ($o =~ m{<div class="post_content">(.*?)<div class="sidebar">}s && $o !~ /archive_intro/) {
    $oc = $1; $oc =~ s{<p class="comments_closed">.*}{}s; $oc =~ s{<div class="prev_next">.*}{}s;
    ($nc) = $nh =~ m{<(?:article|div) class="prose">(.*?)</(?:article|div)>\s*(?:<nav class="post-nav"|</div>\s*<aside)}s;
  } elsif ($o =~ /archive_intro/) {
    $oc = join ' ', map { $_ } $o =~ m{<h2 class="headline">(.*?)</h2>.*?post_excerpt">\s*(.*?)</div>}sg;
    ($nc) = $nh =~ m{<ul class="archive-list"[^>]*>(.*?)</ul>}s;
  } else {
    ($oc) = $o =~ m{<div id="sliding">(.*)<style id="global-styles}s; $oc =~ s{<script.*?</script>}{}sg;
    ($nc) = $nh =~ m{<main id="main">(.*)</main>}s;
  }
  my %have; $have{$_}++ for words($nc // '');
  my %need; $need{$_}++ for words($oc // '');
  my @miss = grep { ($have{$_} // 0) < $need{$_} } sort keys %need;
  # headline check
  my ($oh) = $o =~ m{<h1 class="(?:archive_title )?headline">(.*?)</h1>}s;
  my ($nh1) = $nh =~ m{<h1>(.*?)</h1>}s;
  if (defined $oh && join(' ', words($oh)) ne join(' ', words($nh1 // ''))) { print "HEADLINE DIFF $rel: '$oh' vs '", $nh1 // '', "'\n"; $wbad++ }
  if (@miss) { print "WORDS MISSING $rel: ", join(', ', map { "$_(" . ($need{$_} - ($have{$_} // 0)) . ")" } @miss), "\n"; $wbad++ }
}
print "Wording problems: $wbad\n";
