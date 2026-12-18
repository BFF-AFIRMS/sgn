=head1 DESCRIPTION

Coverage for creating and upload grafts as stocks to the database.
Tests cover the routes: /grafts/upload_verify, /grafts/upload_store

=cut

use strict;
use warnings;

use lib 't/lib';
use SGN::Test::Fixture;
use Test::More;
use Test::WWW::Mechanize;
use LWP::UserAgent;
use CXGN::List;
use File::Slurp;

use Data::Dumper;
use JSON::XS;
use SGN::Model::Cvterm;
local $Data::Dumper::Indent = 0;

my $f = SGN::Test::Fixture->new();
my $schema = $f->bcs_schema;

my $mech = Test::WWW::Mechanize->new;

sub verify_graft_upload {
    my ($file_path, $tsv_content, $sgn_session_id) = @_;

    write_file($file_path, $tsv_content);
    my $ua = LWP::UserAgent->new;
    my $response = $ua->post(
            'http://localhost:3010/ajax/grafts/upload_verify',
            Content_Type => 'form-data',
            Content => [
                graft_uploaded_file => [ $file_path, 'graft_uploaded_file', Content_Type => 'text/html', ],
                sgn_session_id => $sgn_session_id,
            ]
        );
    my $message = $response->decoded_content;
    my $message_hash = JSON::XS->new->decode($message);
    return $message_hash;
}

# Variables to reuse across multiple tests
my $file_path = "/tmp/upload_grafts.tsv";
my $upload_graft_tsv;
my $result;

# =============================================================================
# Authenticate
# =============================================================================

$mech->post_ok('http://localhost:3010/brapi/v1/token', [ "username"=> "janedoe", "password"=> "secretpw", "grant_type"=> "password" ]);
my $response = JSON::XS->new->decode($mech->content);
is($response->{metadata}->{status}->[2]->{message}, 'Login Successfull');
my $sgn_session_id = $response->{access_token};

# =============================================================================
# Validate Graft File
# =============================================================================

my $breeding_program_id = $schema->resultset('Project::Project')->find({name=>'test'})->project_id();

$upload_graft_tsv= (
    "graft accession\tscion accession\trootstock accession
    test_accession1+test_accession2\ttest_accession1\ttest_accession2
    test_accession3+test_accession4\ttest_accession3\ttest_accession4
    " =~ s/^[ ]+//mgr
);
$result = verify_graft_upload($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply($result->{success}, 1, 'upload_verify is success');
is_deeply($result->{missing_accessions}, [], 'upload_verify has no missing_accessions');
is_deeply($result->{grafts_already_present}, [], 'upload_verify has no grafts_already_present');
ok(!defined $result->{errors}, 'upload_verify has no errors');
my $archived_filename_with_path = $result->{archived_filename_with_path};

# =============================================================================
# Store Grafts in Database
# =============================================================================

my $ua = LWP::UserAgent->new;
$response = $ua->post(
    "http://localhost:3010/ajax/grafts/upload_store?archived_filename=$archived_filename_with_path&sgn_session_id=$sgn_session_id"
    );
ok($response->is_success);
my $message = $response->decoded_content;
$result = JSON::XS->new()->decode($message);
my @added_grafts = @{$result->{added_grafts}};
is_deeply($result->{success}, 1, 'upload_store is success');
ok(!defined $result->{errors}, 'upload_store has no error');
is($added_grafts[0][0], 'test_accession1+test_accession2', 'upload_store first graft is test_accession1+test_accession2');
is($added_grafts[1][0], 'test_accession3+test_accession4', 'upload_store first graft is test_accession3+test_accession4');

# =============================================================================
# Check if grafted accessions were created using List validation
# =============================================================================

my $graft_list_id = CXGN::List::create_list($f->dbh(), 'test_graft_list', 'test_desc', 41);
my $graft_list = CXGN::List->new( { dbh => $f->dbh(), list_id => $graft_list_id } );
$graft_list->type("accessions");
$graft_list->add_bulk( [ 'test_accession1+test_accession2', 'test_accession3+test_accession4' ]);
my $items = $graft_list->elements();
my $items_list = $items->[0];

my $validation = CXGN::List::Validate->new();
$validation->validate($schema, 'accessions', $items_list);

# =============================================================================
# Error Handling and Edge Cases
# =============================================================================

# Empty graft accession (error)
$upload_graft_tsv = (
"graft accession\tscion accession\trootstock accession
\ttest_accession1\ttest_accession2
");
$result = verify_graft_upload($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply(
    $result->{errors}, 
    ['Unknown graft accession: Uniquename cannot be an empty string (\'\')'],
    'empty graft accession has expected error'
);

# Empty scion accession (error)
$upload_graft_tsv = (
"graft accession\tscion accession\trootstock accession
test_graft\t\ttest_accession2
");
$result = verify_graft_upload($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply(
    $result->{errors}, 
    ['test_graft: Scion cannot be an empty string (\'\').','test_graft: Parental scion does not exist in the database ().'],
    'empty scion has expected error'
);

# Empty rootstock accession (allowed)
$upload_graft_tsv = (
"graft accession\tscion accession\trootstock accession
test_graft\ttest_accession1\t
");
$result = verify_graft_upload($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply($result->{'missing_accessions'}, [], 'empty rootstock has no missing_accessions');
is_deeply($result->{'grafts_already_present'}, [], 'empty rootstock has no grafts_already_present');
ok(!defined $result->{errors}, 'empty rootstock has no errors');

# Graft accesssion already exists
$upload_graft_tsv = (
"graft accession\tscion accession\trootstock accession
test_accession3\ttest_accession1\ttest_accession2
");
$result = verify_graft_upload($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply(
    $result->{errors}, 
    ['test_accession3: Graft already exists in the database.'],
    'pre-existing graft has expected error'
);

# Missing scion in database (error)
$upload_graft_tsv = (
"graft accession\tscion accession\trootstock accession
test_graft\tmissing_scion\ttest_accession2
");
$result = verify_graft_upload($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply(
    $result->{errors}, 
    ['test_graft: Parental scion does not exist in the database (missing_scion).'],
    'missing scion has expected error'
);

# Missing rootstock in database (error)
$upload_graft_tsv = (
"graft accession\tscion accession\trootstock accession
test_graft\ttest_accession1\tmissing_rootstock
");
$result = verify_graft_upload($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply(
    $result->{errors}, 
    ['test_graft: Parental rootstock does not exist in the database (missing_rootstock).'],
    'missing rootstock has expected error'
);

# File contains duplicate graft accessions
$upload_graft_tsv = (
"graft accession\tscion accession\trootstock accession
test_graft\ttest_accession1\ttest_accession2
test_graft\ttest_accession3\ttest_accession4
");
$result = verify_graft_upload($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply(
    $result->{errors}, 
    ['Graft accession appears multiple times: test_graft'],
    'duplicate graft accessions have expected error'
);

# clean up
#
$f->clean_up_db();

done_testing();
