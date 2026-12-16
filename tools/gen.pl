#!/usr/bin/perl
# Rebuilds the SB2 Advisors site from the static WordPress copy.
# Usage: perl gen.pl <source dir> <output dir> <build dir>
use strict;
use warnings;
use File::Path qw(make_path);
use File::Copy qw(copy);
use File::Find;

my ($SRC, $OUT, $BUILD) = @ARGV;
die "usage: gen.pl SRC OUT BUILD\n" unless $BUILD;

sub slurp { my $f = shift; open my $h, '<:raw', $f or die "$f: $!"; local $/; my $s = <$h>; close $h; $s }
# The firm is now SB2 Advisors. Renames "SB2 Consultants" in any markup form (SB<sub>2</sub> Consultants,
# <strong>SB</strong><sub>2</sub> <strong>Consultants</strong>, ...) in the copied page text.
# Email addresses move from @sb2consultants.com to @sb2advisors.com. Generic uses ("our consultants", "Certified Management Consultant") stay.
sub firm_name { my $s = shift; $s =~ s{(SB(?:\s|&nbsp;|<[^>]*>)*2(?:\s|&nbsp;|<[^>]*>)*)[Cc]onsultants}{${1}Advisors}g; $s =~ s{\@sb2consultants\.com}{\@sb2advisors.com}gi; $s }
sub spew { my ($f, $s) = @_; $s = firm_name($s) if $f =~ /\.html$/; my ($d) = $f =~ m{^(.*)/}; make_path($d) if $d; open my $h, '>:raw', $f or die "$f: $!"; print $h $s; close $h }
sub trim { my $s = shift; $s =~ s/^\s+|\s+$//g; $s }
sub strip_tags { my $s = shift; $s =~ s/<[^>]+>//g; $s =~ s/\s+/ /g; trim($s) }
sub attr_esc { my $s = shift; $s =~ s/"/&quot;/g; $s }

# ---------- Collect pages ----------
my @pages;
find(sub {
  return unless $_ eq 'index.html';
  my $rel = $File::Find::name; $rel =~ s{^\Q$SRC\E/?}{};
  return if $rel =~ m{^\.git/};
  push @pages, $rel;
}, $SRC);
@pages = sort @pages;

my (%P);   # dir => data
for my $rel (@pages) {
  my $dir = $rel; $dir =~ s{index\.html$}{};      # '' or 'about-us/' etc
  my $html = slurp("$SRC/$rel");
  my %d = (dir => $dir, html => $html);
  ($d{title}) = $html =~ m{<title>(.*?)</title>}s;
  ($d{h1}) = $html =~ m{<h1 class="(?:archive_title )?headline">(.*?)</h1>}s;
  $d{archive} = ($html =~ /id="archive_intro"/) ? 1 : 0;
  if ($html =~ m{<p class="previous_post"><a href="([^"]+)"}) { $d{prev} = $1 }
  if ($html =~ m{<p class="next_post"><a href="([^"]+)"}) { $d{next} = $1 }
  if ($d{archive}) {
    my @items;
    while ($html =~ m{<div id="post-\d+" class="post_box(?: top)?" itemscope[^>]*>(.*?)<div id="business_readmore"}sg) {
      my $b = $1; my %it;
      ($it{img}) = $b =~ m{<img[^>]*\ssrc="([^"]+)"};
      ($it{href}, $it{title}) = $b =~ m{<h2 class="headline"><a href="([^"]+)" rel="bookmark">(.*?)</a>}s;
      ($it{excerpt}) = $b =~ m{<div class="post_content post_excerpt">\s*<p>(.*?)</p>}s;
      push @items, \%it;
    }
    $d{items} = \@items;
  } elsif ($html =~ m{<div class="post_content">(.*?)<div class="sidebar">}s) {
    my $c = $1;
    $c =~ s{<p class="comments_closed">.*}{}s;
    $c =~ s{<div class="prev_next">.*}{}s;
    my $opens = () = $c =~ /<div\b/g;
    my $closes = () = $c =~ m{</div>}g;
    while ($closes > $opens && $c =~ s{\s*</div>\s*$}{}s) { $closes-- }
    $d{content} = $c;
  }
  $P{$dir} = \%d;
}

# Articles = everything listed on an archive page
my %is_article;
for my $d (values %P) {
  next unless $d->{archive};
  for my $it (@{$d->{items}}) { my $s = $it->{href}; $s =~ s{^(\.\./)+}{}; $is_article{$s} = 1 }
}

# ---------- Shared bits ----------
my $MC_ACTION = 'https://sb2consultants.us8.list-manage.com/subscribe/post?u=cfc43b1af1ef02b5ad98466dd&amp;id=d6e2ff204d';
my $PHONE = '<a href="tel:+12122714295">212 271 4295</a>';
my $EMAIL = '<a href="mailto:cdellaporte@sb2advisors.com">cdellaporte@sb2advisors.com</a>';
my $BRAND = 'SB<sub>2</sub>';

my %img_alt = (
  'JMScolor_016.jpg' => 'J. Mark Santiago',
  'benson_doug.jpg' => 'P. Douglas Benson',
  'Gera-Vaz.jpg' => 'Gera Vaz',
  '20181006_103240-150x150.jpg' => 'Mike DeLargy',
  'insightpostboxthumb1.png' => 'SB2 InSight',
  'nylj.png' => 'New York Law Journal',
  'logo_ljn_accounting.png' => 'Law Journal Newsletters',
);

sub section_of {
  my $dir = shift;
  return 'home' if $dir eq '';
  return 'about' if $dir eq 'about-us-2/';
  return 'services' if $dir =~ m{^about-us/} || $dir =~ m{^(right-sourcing|crisis-management|actionable-financial-reports|law-firm-evaluator)/$};
  return 'contact' if $dir eq 'contact-us/';
  return 'insights' if $dir =~ m{^category/insights/} || $is_article{$dir} || $dir eq 'our-insights/';
  return '';
}

sub head {
  my (%a) = @_;
  my $p = $a{p};
  my $robots = $a{noindex} ? qq{\n<meta name="robots" content="noindex">} : '';
  return <<"HTML";
<!DOCTYPE html>
<html lang="en" class="no-js">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>$a{title}</title>
<meta name="description" content="$a{desc}">$robots
<meta name="theme-color" content="#900028">
<script>document.documentElement.className = 'js';</script>
<link rel="preload" href="${p}assets/fonts/inter.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="${p}assets/css/site.css">
<link rel="icon" href="${p}favicon.ico">
<script src="${p}assets/js/site.js" defer></script>
</head>
HTML
}

sub header {
  my ($p, $dir) = @_;
  my $home = $p eq '' ? './' : $p;
  my $sec = section_of($dir);
  my @nav = (
    ['', $home, 'Home', 'home'],
    ['about-us-2/', "${p}about-us-2/", 'About Us', 'about'],
    ['about-us/', "${p}about-us/", 'Services', 'services'],
    ['category/insights/', "${p}category/insights/", 'Our Insights', 'insights'],
    ['contact-us/', "${p}contact-us/", 'Contact Us', 'contact'],
  );
  my $items = '';
  for my $n (@nav) {
    my ($target, $href, $label, $key) = @$n;
    my $attr = '';
    if ($dir eq $target) { $attr = ' aria-current="page"' }
    elsif ($sec eq $key) { $attr = ' class="is-section"' }
    my $li = $key eq 'contact' ? '<li class="nav-cta">' : '<li>';
    $items .= qq{      $li<a href="$href"$attr>$label</a></li>\n};
  }
  return <<"HTML";
<body>
<a class="skip-link" href="#main">Skip to main content</a>
<header class="site-header">
  <div class="wrap header-inner">
    <a class="brand" href="$home"><img src="${p}wp-content/uploads/sb2logonew.png" alt="SB2 Advisors home" width="200" height="61"></a>
    <button class="nav-toggle" type="button" aria-expanded="false" aria-controls="site-nav"><span class="nav-toggle-icon" aria-hidden="true"></span>Menu</button>
    <nav id="site-nav" class="site-nav" aria-label="Main">
      <ul>
$items      </ul>
    </nav>
  </div>
</header>
HTML
}

sub signup_form {
  return <<"HTML";
<form class="signup" action="$MC_ACTION" method="post" target="_blank">
  <div class="signup-row">
    <div class="field"><label for="nl-name">Name</label><input id="nl-name" type="text" name="NAME" autocomplete="name"></div>
    <div class="field"><label for="nl-email">Email</label><input id="nl-email" type="email" name="EMAIL" autocomplete="email" required></div>
    <div class="hp" aria-hidden="true"><input type="text" name="b_cfc43b1af1ef02b5ad98466dd_d6e2ff204d" tabindex="-1" value=""></div>
    <button class="btn btn-primary" type="submit">Get Started</button>
  </div>
</form>
HTML
}

sub aside {
  my ($p, $dir) = @_;
  my $form = signup_form();
  my $contact = $dir eq 'contact-us/' ? '' : <<"HTML";
  <section class="card aside-contact" aria-labelledby="aside-contact-title">
    <h2 id="aside-contact-title">Contact Us</h2>
    <address>641 Lexington Avenue, Suite 1300<br>New York, NY 10022<br>$PHONE</address>
    <a class="text-link" href="${p}contact-us/">Contact details</a>
  </section>
HTML
  return <<"HTML";
<aside class="aside" aria-label="Newsletter and contact">
  <section class="card aside-newsletter" aria-labelledby="nl-title">
    <h2 id="nl-title">Newsletter</h2>
    <p>Receive Our Newest Insights and Articles</p>
$form  </section>
$contact</aside>
HTML
}

sub footer {
  my $p = shift;
  my $home = $p eq '' ? './' : $p;
  return <<"HTML";
<footer class="site-footer">
  <div class="wrap footer-top">
    <div class="footer-brand">
      <p class="wordmark"><span class="sb">$BRAND</span> Advisors</p>
      <p class="tagline">Experience Matters</p>
      <div class="rule" aria-hidden="true"></div>
    </div>
    <nav aria-label="Footer">
      <h2>Explore</h2>
      <ul>
        <li><a href="$home">Home</a></li>
        <li><a href="${p}about-us-2/">About Us</a></li>
        <li><a href="${p}about-us/">Services</a></li>
        <li><a href="${p}category/insights/">Our Insights</a></li>
        <li><a href="${p}contact-us/">Contact Us</a></li>
      </ul>
    </nav>
    <div>
      <h2>Services</h2>
      <ul>
        <li><a href="${p}about-us/right-sourcing-business-case-development/">Right Sourcing Business Case Development</a></li>
        <li><a href="${p}about-us/merger-acquisition-services/">Merger / Acquisition Services</a></li>
        <li><a href="${p}about-us/business-development-coaching/">Business Development Coaching</a></li>
      </ul>
    </div>
    <div>
      <h2>Contact</h2>
      <address>$BRAND Advisors<br>641 Lexington Avenue<br>Suite 1300<br>New York, NY 10022<br>$PHONE<br>$EMAIL</address>
    </div>
  </div>
  <div class="footer-bottom"><div class="wrap"><p>&copy; $BRAND Advisors. All rights reserved.</p></div></div>
</footer>
</body>
</html>
HTML
}

sub page_hero {
  my ($p, $crumbs, $h1, $sub) = @_;
  my $home = $p eq '' ? './' : $p;
  my $ol = qq{<li><a href="$home">Home</a></li>};
  for my $c (@$crumbs) {
    my ($label, $href) = @$c;
    $ol .= defined $href ? qq{<li><a href="$href">$label</a></li>} : qq{<li><span aria-current="page">$label</span></li>};
  }
  my $subp = $sub ? qq{\n    <p class="page-sub">$sub</p>} : '';
  return <<"HTML";
<main id="main">
<div class="page-hero">
  <div class="wrap">
    <nav class="breadcrumb" aria-label="Breadcrumb"><ol>$ol</ol></nav>
    <h1>$h1</h1>$subp
  </div>
</div>
HTML
}

sub slugify { my $s = lc strip_tags(shift); $s =~ s/&[^;]+;//g; $s =~ s/[^a-z0-9]+/-/g; $s =~ s/^-|-$//g; $s }

# ---------- Content cleanup ----------
sub clean_table {
  my $t = shift;
  my @rows;
  while ($t =~ m{<tr[^>]*>(.*?)</tr>}sg) {
    my $r = $1; my @cells;
    while ($r =~ m{<t[dh][^>]*>(.*?)</t[dh]>}sg) { push @cells, trim($1) }
    push @rows, \@cells;
  }
  my $empty = sub { my $x = shift; $x = '' unless defined $x; $x =~ s/<[^>]+>//g; $x =~ s/&nbsp;|\xC2\xA0|\s//g; $x eq '' };
  @rows = grep { my $r = $_; grep { !$empty->($_) } @$r } @rows;
  my $ncol = 0; for (@rows) { $ncol = @$_ if @$_ > $ncol }
  my @keep = grep { my $c = $_; grep { !$empty->($_->[$c]) } @rows } 0 .. $ncol - 1;
  my $out = qq{<div class="table-wrap"><table>\n};
  # a first row whose cells are all bold is a header row
  my $isb = sub { my $x = shift // ''; $x =~ s{</?p>}{}g; $x =~ m{^\s*<b>.*</b>\s*$}s };
  if (@rows > 1 && !grep { !$isb->($rows[0][$_]) } @keep) {
    my $h = shift @rows;
    $out .= '<thead><tr>' . join('', map { my $x = $h->[$_]; $x =~ s{</?(?:p|b)>}{}g; '<th scope="col">' . trim($x) . '</th>' } @keep) . "</tr></thead>\n";
  }
  $out .= "<tbody>\n";
  for my $r (@rows) { $out .= '<tr>' . join('', map { '<td>' . ($r->[$_] // '') . '</td>' } @keep) . "</tr>\n" }
  return $out . "</tbody>\n</table></div>";
}

sub clean_content {
  my ($c, $dir) = @_;
  $c =~ s{<p>\s*<span id="more-\d+"></span>\s*</p>\s*}{}g;
  $c =~ s{<span id="more-\d+"></span>}{}g;
  $c =~ s{\xC3\xAF\xC2\xBF\xC2\xBD}{}g;                       # stray broken character
  $c =~ s{<span style="color: #(?:993300|900028);">}{<span class="brand-name">}g;
  $c =~ s{\s+style="[^"]*"}{}g;
  $c =~ s{\s+align="[^"]*"}{}g;
  $c =~ s{<(table|tbody|tr|td|th)\b[^>]*>}{<$1>}g;
  $c =~ s{<table>.*?</table>}{clean_table($&)}sge;
  $c =~ s{(<a href="mailto:[^"]*")\s+target="_blank"}{$1}g;
  $c =~ s{<a href="http://localhost[^"]*">(.*?)</a>}{$1}g;      # dead WordPress dashboard link
  $c =~ s{<b>\s*</b>}{}g;
  $c =~ s{<p>(?:\s|&nbsp;|\xC2\xA0|<b>\s*</b>)*</p>\s*}{}g;
  $c =~ s{<(h[1-6])>\s*</\1>\s*}{}g;
  $c =~ s{<(h\d)([^>]*)>\s*<strong>(.*?)</strong>\s*</\1>}{<$1$2>$3</$1>}g;
  $c =~ s{</ul>\s*<ul>}{\n}g;
  $c =~ s{</ol>\s*<ol>}{\n}g;
  # images: alt text, lazy loading
  for my $f (keys %img_alt) {
    my $alt = $img_alt{$f};
    $c =~ s{(<img\b[^>]*\bsrc="[^"]*/\Q$f\E"[^>]*\balt=")[^"]*"}{$1$alt"}g;
  }
  $c =~ s{<img\b(?![^>]*\bloading=)}{<img loading="lazy"}g;
  # headings: top level inside content becomes h2
  my $min = 9; while ($c =~ /<h([1-6])\b/g) { $min = $1 if $1 < $min }
  if ($min < 9 && $min != 2) {
    my $shift = 2 - $min;
    $c =~ s{<(/?)h([1-6])\b}{my $n = $2 + $shift; $n = 6 if $n > 6; "<$1h$n"}ge;
  }
  return trim($c);
}

sub about_us_specials {
  my $c = shift;
  $c =~ s{<p><a href="#what">What We Are</a><br />\s*<a href="#who">Who We Are</a></p>}
         {<nav class="toc" aria-label="On this page"><p class="toc-title">On this page</p><ul><li><a href="#what">What We Are</a></li><li><a href="#who">Who We Are</a></li></ul></nav>};
  if ($c =~ m{^(.*?<h2 id="who">.*?</h2>)(.*)$}s) {
    my ($before, $rest) = ($1, $2);
    my @chunks = grep { /\S/ } split /(?=<h3)/, $rest;
    $rest = join "\n", map {
      my $chunk = $_;
      my $id = $chunk =~ /<h3[^>]*>(.*?)<\/h3>/s ? slugify($1) : 'bio';
      # put the portrait at the top of the bio, beside the opening paragraph
      if ($chunk =~ s{\s*(<img\b[^>]*>)\s*}{ }) { my $img = $1; $chunk =~ s{(</h3>)}{$1\n$img} }
      $chunk =~ s{<p>\s+}{<p>}g;
      qq{<section class="bio" id="$id">\n} . trim($chunk) . "\n</section>"
    } @chunks;
    $c = "$before\n$rest";
  }
  return $c;
}

sub services_specials {
  my $c = shift;
  my %fix = ('Strategic Cost Reduction' => '#scr', 'Secretarial Re-Alignment' => '#sra', 'Objective Manager' => '#om');
  $c =~ s{<h3>Secretarial Re-Alignment</h3>}{<h3 id="sra">Secretarial Re-Alignment</h3>};
  $c =~ s{<h3 id="fmar">Objective Manager</h3>}{<h3 id="om">Objective Manager</h3>};
  $c =~ s{<p>((?:(?!</p>).)*?services:)<br />\s*((?:(?!</p>).)*)</p>}{
    my ($intro, $list) = ($1, $2);
    my (@groups);
    for my $line (split m{<br />\s*}, $list) {
      my ($href, $text) = $line =~ m{href="([^"]+)">([^<]+)</a>} or next;
      $href = $fix{$text} if $fix{$text};
      if ($line =~ /<strong>/) { push @groups, { title => $text, href => $href, items => [] } }
      else { push @{$groups[-1]{items}}, qq{<li><a href="$href">$text</a></li>} }
    }
    my $g = join '', map { qq{<div class="toc-group"><p class="toc-group-title"><a href="$_->{href}">$_->{title}</a></p><ul>} . join('', @{$_->{items}}) . '</ul></div>' } @groups;
    "<p>$intro</p>\n<nav class=\"toc\" aria-label=\"Services on this page\"><p class=\"toc-title\">Our services</p><div class=\"toc-groups\">$g</div></nav>";
  }se;
  return $c;
}

sub meta_desc {
  my $c = shift;
  for my $para ($c =~ m{<p>(.*?)</p>}sg) {
    my $t = strip_tags($para);
    next if length($t) < 80;
    if (length($t) > 158) { $t = substr($t, 0, 155); $t =~ s/\s+\S*$//; $t .= '&#8230;' }
    return attr_esc($t);
  }
  return 'SB2 Advisors works with law firms to improve their operational, management and profitability performance.';
}

sub title_of { my $dir = shift; my $d = $P{$dir}; return $d ? ($d->{h1} // $d->{title}) : undef }
sub dir_from_href { my $h = shift; $h =~ s{^(\.\./)+}{}; $h }

# ---------- Build pages ----------
for my $dir (sort keys %P) {
  my $d = $P{$dir};
  my $depth = () = $dir =~ m{/}g;
  my $p = '../' x $depth;
  my $out;

  if ($dir eq '') { $out = build_home($d); }
  elsif ($d->{archive}) {
    my $h1 = $d->{h1};
    my ($pg) = $dir =~ m{page/(\d+)/$};
    my $is_insights = $dir =~ m{^category/insights/};
    my $crumbs = $is_insights
      ? ($pg ? [["Our Insights", "${p}category/insights/"], ["Page $pg", undef]] : [["Our Insights", undef]])
      : [[$h1, undef]];
    my $cards = '';
    for my $it (@{$d->{items}}) {
      my ($file) = $it->{img} =~ m{([^/]+)$};
      my $alt = $img_alt{$file} // '';
      my $ex = $it->{excerpt}; $ex =~ s/\s*\[\.\.\.\]\s*$/&#8230;/;
      $cards .= <<"HTML";
    <li class="card insight-card">
      <a class="thumb" href="$it->{href}" tabindex="-1" aria-hidden="true"><img src="$it->{img}" alt="$alt" width="250" height="250" loading="lazy"></a>
      <div class="card-body">
        <h2><a href="$it->{href}">$it->{title}</a></h2>
        <p>$ex</p>
        <a class="text-link" href="$it->{href}">Read more<span class="visually-hidden">: $it->{title}</span></a>
      </div>
    </li>
HTML
    }
    my $pager = '';
    if ($is_insights) {
      my $cur = $pg // 1; my $last = 3;
      my $url = sub { my $n = shift; $n == 1 ? "${p}category/insights/" : "${p}category/insights/page/$n/" };
      my @li;
      push @li, qq{<li><a href="} . $url->($cur - 1) . qq{" rel="prev">&larr; Newer</a></li>} if $cur > 1;
      for my $n (1 .. $last) {
        push @li, $n == $cur ? qq{<li><span aria-current="page">$n</span></li>} : qq{<li><a href="} . $url->($n) . qq{"><span class="visually-hidden">Page </span>$n</a></li>};
      }
      push @li, qq{<li><a href="} . $url->($cur + 1) . qq{" rel="next">Older &rarr;</a></li>} if $cur < $last;
      $pager = qq{  <nav class="pagination" aria-label="Insights pages"><ul>} . join('', @li) . "</ul></nav>\n";
    }
    my $sub = $pg ? "Page $pg of 3" : undef;
    $out = head(p => $p, title => ($pg ? "Insights, page $pg" : $h1) . ' | SB2 Advisors',
                desc => 'Insights: articles on law firm management, strategy and profitability from SB2 Advisors.')
         . header($p, $dir)
         . page_hero($p, $crumbs, $h1, $sub)
         . qq{<div class="page-body">\n<div class="wrap layout">\n<div>\n  <ul class="archive-list" role="list">\n$cards  </ul>\n$pager</div>\n}
         . aside($p, $dir)
         . "</div>\n</div>\n</main>\n"
         . footer($p);
  }
  else {
    my $c = clean_content($d->{content} // '', $dir);
    $c = about_us_specials($c) if $dir eq 'about-us-2/';
    $c = services_specials($c) if $dir eq 'about-us/';
    if ($dir eq 'contact-us/') {
      $c =~ s{212 271 4295}{$PHONE};
      $c = qq{<div class="card contact-card">\n$c\n</div>};
    }
    if ($dir eq 'our-insights/' && $c !~ /\S/) {
      $c = qq{<p><a class="btn btn-primary" href="${p}category/insights/">Browse all Insights</a></p>};
    }
    my $h1 = $d->{h1};
    my $crumbs;
    if ($is_article{$dir}) { $crumbs = [["Our Insights", "${p}category/insights/"], [$h1, undef]] }
    elsif ($dir =~ m{^about-us/.+}) { $crumbs = [["Services", "${p}about-us/"], [$h1, undef]] }
    else { $crumbs = [[$h1, undef]] }

    my $postnav = '';
    if ($d->{prev} || $d->{next}) {
      my @li;
      if ($d->{prev}) { my $t = title_of(dir_from_href($d->{prev})); push @li, qq{<li class="prev"><a href="$d->{prev}" rel="prev"><span class="label">&larr; Previous article</span><span class="title">$t</span></a></li>} }
      if ($d->{next}) { my $t = title_of(dir_from_href($d->{next})); my $cls = $d->{prev} ? 'next' : 'next next-only'; push @li, qq{<li class="$cls"><a href="$d->{next}" rel="next"><span class="label">Next article &rarr;</span><span class="title">$t</span></a></li>} }
      $postnav = qq{  <nav class="post-nav" aria-label="More insights"><ul>} . join('', @li) . "</ul></nav>\n";
    }
    my $tag = $is_article{$dir} ? 'article' : 'div';
    $out = head(p => $p, title => "$d->{title} | SB2 Advisors", desc => meta_desc($c), noindex => ($dir eq 'sample-page/'))
         . header($p, $dir)
         . page_hero($p, $crumbs, $h1)
         . qq{<div class="page-body">\n<div class="wrap layout">\n<div class="main-col">\n<$tag class="prose">\n$c\n</$tag>\n$postnav</div>\n}
         . aside($p, $dir)
         . "</div>\n</div>\n</main>\n"
         . footer($p);
  }
  spew("$OUT/${dir}index.html", $out);
}

sub build_home {
  my $d = shift;
  my $h = $d->{html};
  my $p = '';
  # case results (former slider)
  my $results = '';
  while ($h =~ m{url\((wp-content/uploads/[^)]+)\).*?<h2[^>]*>(.*?)</h2>\s*<blockquote[^>]*><p[^>]*>(.*?)</p><cite><a[^>]*href="([^"]+)">}sg) {
    my ($img, $t, $txt, $href) = ($1, $2, $3, $4);
    $results .= <<"HTML";
      <li class="card result-card">
        <img class="result-img" src="$img" alt="" width="900" height="485" loading="lazy">
        <div class="card-body">
          <h3><a href="$href">$t</a></h3>
          <p>$txt</p>
          <a class="text-link" href="$href">Read more<span class="visually-hidden">: $t</span></a>
        </div>
      </li>
HTML
  }
  # services
  my $services = '';
  while ($h =~ m{<h3 class="title">(.*?)</h3>\s*</div>\s*<p>\s*(.*?)\s*</p>\s*<a href="([^"]+)"}sg) {
    my ($t, $txt, $href) = ($1, trim($2), $3);
    $services .= <<"HTML";
      <li class="card service-card">
        <div class="service-icon" aria-hidden="true"><img src="wp-content/uploads/shakeicon.jpg" alt="" width="40" height="40"></div>
        <h3><a href="$href">$t</a></h3>
        <p>$txt</p>
        <a class="text-link" href="$href">Read more<span class="visually-hidden">: $t</span></a>
      </li>
HTML
  }
  # insights
  my $insights = '';
  while ($h =~ m{<div class="lat-news-main">.*?<img[^>]*src="([^"]+)".*?<h3><a title="[^"]*" href="([^"]+)">(.*?)</a></h3>\s*<p>\s*(.*?)\s*</p>}sg) {
    my ($img, $href, $t, $ex) = ($1, $2, $3, trim($4));
    $insights .= <<"HTML";
      <li class="card insight-card">
        <a class="thumb" href="$href" tabindex="-1" aria-hidden="true"><img src="$img" alt="SB2 InSight" width="250" height="250" loading="lazy"></a>
        <div class="card-body">
          <h3><a href="$href">$t</a></h3>
          <p>$ex&#8230;</p>
          <a class="text-link" href="$href">Read more<span class="visually-hidden">: $t</span></a>
        </div>
      </li>
HTML
  }
  die "home parse failed" unless $results && $services && $insights;
  my $form = signup_form();
  return head(p => $p, title => 'SB2 Advisors | Experience Matters',
              desc => 'SB2 Advisors works with law firms to improve their operational, management and profitability performance.')
    . header($p, '')
    . <<"HTML"
<main id="main">
<section class="hero">
  <div class="wrap">
    <div class="hero-inner">
      <p class="eyebrow">Experience Matters</p>
      <h1>$BRAND Advisors works with law firms to improve their operational, management and profitability performance.</h1>
      <p class="lead">Our approach is collaborative and begins with the premise that &#8220;one size does NOT fit all&#8221;, that each client is unique and each solution custom.</p>
      <div class="hero-actions">
        <a class="btn btn-light" href="about-us/">Our Services</a>
        <a class="btn btn-outline-light" href="contact-us/">Contact Us</a>
      </div>
    </div>
  </div>
</section>

<section class="section" aria-labelledby="services-title">
  <div class="wrap">
    <div class="section-head section-head-row">
      <div>
        <p class="eyebrow">Services</p>
        <h2 id="services-title">How we help law firms</h2>
      </div>
      <a class="text-link" href="about-us/">View all services</a>
    </div>
    <ul class="grid grid-3" role="list">
$services    </ul>
  </div>
</section>

<section class="section section-alt" aria-labelledby="results-title">
  <div class="wrap">
    <div class="section-head">
      <p class="eyebrow">Client results</p>
      <h2 id="results-title">Selected engagements</h2>
    </div>
    <ul class="grid grid-4" role="list">
$results    </ul>
  </div>
</section>

<section class="cta-band" aria-label="About our services">
  <div class="wrap">
    <p>Find out how $BRAND Advisors can improve your firm&#39;s operations.</p>
    <a class="btn btn-light" href="about-us/">Read More</a>
  </div>
</section>

<section class="section home-insights" aria-labelledby="insights-title">
  <div class="wrap">
    <div class="section-head section-head-row">
      <div>
        <p class="eyebrow">Insights</p>
        <h2 id="insights-title">Some of our InSights</h2>
      </div>
      <a class="text-link" href="category/insights/">All insights</a>
    </div>
    <ul class="grid grid-3" role="list">
$insights    </ul>
  </div>
</section>

<section class="newsletter-band" aria-labelledby="nl-title">
  <div class="wrap">
    <div>
      <h2 id="nl-title">Newsletter</h2>
      <p>Receive Our Newest Insights and Articles</p>
    </div>
$form  </div>
</section>
</main>
HTML
    . footer($p);
}

# ---------- 404 ----------
spew("$OUT/404.html", <<'HTML');
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Page not found | SB2 Advisors</title>
<meta name="robots" content="noindex">
<style>
body{margin:0;font-family:system-ui,-apple-system,"Segoe UI",Roboto,Arial,sans-serif;color:#1d1b1e;background:#f8f6f3;display:grid;min-height:100vh;place-items:center;padding:1.5rem;box-sizing:border-box;border-top:4px solid #900028}
main{max-width:32rem;text-align:center}
p.code{font:600 .85rem/1 system-ui,sans-serif;letter-spacing:.14em;text-transform:uppercase;color:#900028}
h1{font-family:Georgia,"Times New Roman",serif;font-size:2.2rem;margin:.5rem 0 1rem}
a.btn{display:inline-block;margin-top:1rem;background:#900028;color:#fff;padding:.8rem 1.4rem;border-radius:6px;text-decoration:none;font-weight:600}
a.btn:hover{background:#6e001f}
a:focus-visible{outline:3px solid #900028;outline-offset:3px}
</style>
</head>
<body>
<main>
<p class="code">Error 404</p>
<h1>Page not found</h1>
<p>The page you were looking for does not exist.</p>
<a class="btn" id="home" href="/">Return to the home page</a>
</main>
<script>
(function(){var m=location.pathname.match(/^\/sb2tuneup\//);document.getElementById('home').href=m?'/sb2tuneup/':'/';})();
</script>
</body>
</html>
HTML

# ---------- Static assets ----------
find({ no_chdir => 1, wanted => sub {
  return unless -f $_;
  my $rel = $_; $rel =~ s{^\Q$SRC\E/}{};
  # A file at the same path under BUILD replaces the source copy (the SB2 Advisors logo).
  spew("$OUT/$rel", slurp(-f "$BUILD/$rel" ? "$BUILD/$rel" : $_));
}}, "$SRC/wp-content/uploads");
copy("$SRC/wp-content/themes/thesis/lib/images/favicon.ico", "$OUT/favicon.ico") or die "favicon: $!";
for my $f (qw(assets/css/site.css assets/js/site.js assets/fonts/inter.woff2 assets/fonts/inter-italic.woff2 assets/fonts/source-serif-4.woff2)) {
  spew("$OUT/$f", slurp("$BUILD/$f"));
}
spew("$OUT/.nojekyll", '');
print scalar(keys %P), " pages built, ", scalar(keys %is_article), " articles\n";
