=head1 DESCRIPTION

Tests for the trial field map overlays endpoint
(/ajax/breeders/trial/:trial_id/fieldmap_overlays): reading and storing the
JSON array of overlay elements, rejection of malformed payloads, clearing the
stored value with an empty array or empty value, and the privilege check on
writes. The stored value is a project property (fieldmap_overlays_json), so no
plots or layout are needed for these checks.

=cut

use strict;
use warnings;

use lib 't/lib';
use SGN::Test::Fixture;
use Test::More;
use Test::WWW::Mechanize;
use JSON;

my $f = SGN::Test::Fixture->new();
my $schema = $f->bcs_schema;

my $trial_id = $schema->resultset('Project::Project')->find({ name => 'Kasese solgs trial' })->project_id();
my $url = "http://localhost:3010/ajax/breeders/trial/$trial_id/fieldmap_overlays";

# Log in as the curator so that writes are allowed
my $mech = Test::WWW::Mechanize->new;
$mech->get_ok('http://localhost:3010/ajax/user/login?username=janedoe&password=secretpw', 'login as curator');
my $response = decode_json $mech->content;
is($response->{message}, 'Login successful', 'curator logged in');

# Nothing stored yet
$mech->get_ok($url, 'get fieldmap overlays before anything is stored');
$response = decode_json $mech->content;
is_deeply($response, { overlays => undef }, 'a fresh trial has no overlays');

# Store an array of overlays
my $overlays = [
    { id => 'ov-1', type => 'line', x1 => 1, y1 => 8, x2 => 5, y2 => 8, color => '#d62728', strokeWidth => 3 },
    { id => 'ov-2', type => 'text', x => 3, y => 8.5, text => 'Gate', color => '#000000', fontSize => 12 },
];
$mech->post_ok($url, [ overlays => encode_json($overlays) ], 'store the overlays');
$response = decode_json $mech->content;
is_deeply($response, { success => 1 }, 'overlays stored');

$mech->get_ok($url, 'get fieldmap overlays after storing');
$response = decode_json $mech->content;
is_deeply(decode_json($response->{overlays}), $overlays, 'the stored overlays are returned');

# Storing again replaces the stored array
my $replacement = [
    { id => 'ov-3', type => 'marker', x => 2.5, y => 3, label => 'Stake 1', color => '#1f77b4' },
];
$mech->post_ok($url, [ overlays => encode_json($replacement) ], 'replace the overlays');
$response = decode_json $mech->content;
is_deeply($response, { success => 1 }, 'replacement stored');
$mech->get_ok($url, 'get fieldmap overlays after replacing');
$response = decode_json $mech->content;
is_deeply(decode_json($response->{overlays}), $replacement, 'the replaced overlays are returned');

# Malformed payloads are rejected and leave the stored value alone
$mech->post_ok($url, [ overlays => 'not json' ], 'post overlays that are not json');
$response = decode_json $mech->content;
is($response->{error}, 'Fieldmap overlays must be a JSON array.', 'non-json payload is rejected');

$mech->post_ok($url, [ overlays => encode_json({ type => 'line' }) ], 'post an overlays object instead of an array');
$response = decode_json $mech->content;
is($response->{error}, 'Fieldmap overlays must be a JSON array.', 'an object instead of an array is rejected');

$mech->post_ok($url, [ overlays => encode_json(['line']) ], 'post an array of non-objects');
$response = decode_json $mech->content;
is($response->{error}, 'Every fieldmap overlay must be an object with a type.', 'a non-object overlay is rejected');

$mech->post_ok($url, [ overlays => encode_json([{ id => 'ov-4' }]) ], 'post an overlay with no type');
$response = decode_json $mech->content;
is($response->{error}, 'Every fieldmap overlay must be an object with a type.', 'an overlay without a type is rejected');

$mech->get_ok($url, 'get fieldmap overlays after the rejected writes');
$response = decode_json $mech->content;
is_deeply(decode_json($response->{overlays}), $replacement, 'rejected writes did not change the stored overlays');

# ... and a scalar type is rejected too
$mech->post_ok($url, [ overlays => encode_json([{ type => ['line'] }]) ], 'post an overlay whose type is not a string');
$response = decode_json $mech->content;
is($response->{error}, 'Every fieldmap overlay must be an object with a type.', 'a non-string type is rejected');

# An empty array clears the stored overlays
$mech->post_ok($url, [ overlays => encode_json([]) ], 'clear the overlays with an empty array');
$response = decode_json $mech->content;
is_deeply($response, { success => 1 }, 'empty array accepted');
$mech->get_ok($url, 'get fieldmap overlays after clearing');
$response = decode_json $mech->content;
is_deeply($response, { overlays => undef }, 'an empty array removes the stored overlays');

# Store again, then clear with an empty value
$mech->post_ok($url, [ overlays => encode_json($overlays) ], 'store the overlays again');
$mech->get_ok($url, 'get fieldmap overlays after storing again');
$response = decode_json $mech->content;
is_deeply(decode_json($response->{overlays}), $overlays, 'the overlays came back');

$mech->post_ok($url, [ overlays => '' ], 'clear the overlays with an empty value');
$response = decode_json $mech->content;
is_deeply($response, { success => 1 }, 'empty value accepted');
$mech->get_ok($url, 'get fieldmap overlays after clearing with an empty value');
$response = decode_json $mech->content;
is_deeply($response, { overlays => undef }, 'an empty value removes the stored overlays');

# Reads are open to anonymous users
my $anonymous = Test::WWW::Mechanize->new;
$anonymous->get_ok($url, 'anonymous get of fieldmap overlays');
$response = decode_json $anonymous->content;
is_deeply($response, { overlays => undef }, 'anonymous users can read the overlays');

# Writes are refused for anonymous users
$anonymous->post_ok($url, [ overlays => encode_json($overlays) ], 'anonymous post of overlays');
$response = decode_json $anonymous->content;
is($response->{error}, 'You have insufficient access privileges to edit this trial.', 'anonymous write is refused');

# ... and for logged in users without edit privileges
my $user_mech = Test::WWW::Mechanize->new;
$user_mech->get_ok('http://localhost:3010/ajax/user/login?username=freddy&password=atgc', 'login as a non-curator user');
$response = decode_json $user_mech->content;
is($response->{message}, 'Login successful', 'non-curator logged in');

$user_mech->post_ok($url, [ overlays => encode_json($overlays) ], 'non-curator post of overlays');
$response = decode_json $user_mech->content;
is($response->{error}, 'You have insufficient access privileges to edit this trial.', 'a user without edit privileges cannot store overlays');

$anonymous->get_ok($url, 'get fieldmap overlays after the refused writes');
$response = decode_json $anonymous->content;
is_deeply($response, { overlays => undef }, 'refused writes did not store anything');

$f->clean_up_db();
done_testing();
