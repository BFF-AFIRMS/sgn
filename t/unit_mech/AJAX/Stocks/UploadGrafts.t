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
use File::Basename;
use File::Slurp;

use Data::Dumper;
use JSON::XS;
use SGN::Model::Cvterm;
local $Data::Dumper::Indent = 0;

my $f = SGN::Test::Fixture->new();
my $schema = $f->bcs_schema;

my $mech = Test::WWW::Mechanize->new;

sub graft_upload_verify {
    my ($file_path, $tsv_content, $sgn_session_id) = @_;

    my $file_name = basename($file_path);

    write_file($file_path, $tsv_content);
    my $ua = LWP::UserAgent->new;
    my $response = $ua->post(
            'http://localhost:3010/ajax/grafts/upload_verify',
            Content_Type => 'form-data',
            Content => [
                graft_uploaded_file => [ $file_path, $file_name, Content_Type => 'text/html', ],
                sgn_session_id => $sgn_session_id,
            ]
        );
    my $message = $response->decoded_content;
    my $result= JSON::XS->new->decode($message);
    return $result;
}

sub graft_upload_store {
    my ($archived_filename_with_path, $sgn_session_id) = @_;

    my $ua = LWP::UserAgent->new;
    my $response = $ua->post(
        "http://localhost:3010/ajax/grafts/upload_store?archived_filename=$archived_filename_with_path&sgn_session_id=$sgn_session_id"
    );
    my $message = $response->decoded_content;
    my $result = JSON::XS->new()->decode($message);
    return $result;
}

# Variables to reuse across multiple tests
my $file_path = "/tmp/upload_grafts.tsv";
my $upload_graft_tsv;
my $result;
my @added_grafts;

# =============================================================================
# Authenticate
# =============================================================================

$mech->post_ok('http://localhost:3010/brapi/v1/token', [ "username"=> "janedoe", "password"=> "secretpw", "grant_type"=> "password" ]);
my $response = JSON::XS->new->decode($mech->content);
is($response->{metadata}->{status}->[2]->{message}, 'Login Successfull');
my $sgn_session_id = $response->{access_token};

# =============================================================================
# Verify Graft File
# =============================================================================

my $breeding_program_id = $schema->resultset('Project::Project')->find({name=>'test'})->project_id();

$upload_graft_tsv= (
    "graft accession\tscion accession\trootstock accession
    test_accession1+test_accession2\ttest_accession1\ttest_accession2
    test_accession3+test_accession4\ttest_accession3\ttest_accession4
    " =~ s/^[ ]+//mgr
);
$result = graft_upload_verify($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply($result->{success}, 1, 'upload_verify is success');
is_deeply($result->{missing_accessions}, [], 'upload_verify has no missing_accessions');
is_deeply($result->{grafts_already_present}, [], 'upload_verify has no grafts_already_present');
ok(!defined $result->{errors}, 'upload_verify has no verify errors');

# =============================================================================
# Store Grafts in Database
# =============================================================================

$result = graft_upload_store($result->{archived_filename_with_path}, $sgn_session_id);
@added_grafts = @{$result->{added_grafts}};
is_deeply($result->{success}, 1, 'upload_store is success');
ok(!defined $result->{errors}, 'upload_store has no store errors');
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
# Wrong file format (error)
# =============================================================================

# Wrong file format (error)
$upload_graft_tsv = ("");
# Verify
$result = graft_upload_verify($file_path . ".xlsx", $upload_graft_tsv, $sgn_session_id);
is_deeply(
    $result->{errors},
    ['Grafting upload requires a tab delimited file. Excel files (.xls and .xlsx) are currently not supported. Please convert the file and try again.'],
    'Excel file format has expected verify errors'
);

# =============================================================================
# No authentication (error)
# =============================================================================

$upload_graft_tsv = ("");
$result = graft_upload_verify($file_path . ".xlsx", $upload_graft_tsv);
is_deeply(
    $result->{errors},
    ['You must be logged in to upload grafts!'],
    'No sgn_session_id has expected verify errors'
);
$result = graft_upload_store($file_path . ".xlsx", $upload_graft_tsv);
is_deeply(
    $result->{errors},
    ['You must be logged in to upload grafts!'],
    'No sgn_session_id has expected store errors'
);

# =============================================================================
# Empty graft accession (error)
# =============================================================================

$upload_graft_tsv = (
"graft accession\tscion accession\trootstock accession
\ttest_accession1\ttest_accession2
");
# Verify
$result = graft_upload_verify($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply(
    $result->{errors}, 
    ['Unknown graft accession: Uniquename cannot be an empty string (\'\')'],
    'empty graft accession has expected verify errors'
);
# Upload
$result = graft_upload_store($result->{archived_filename_with_path}, $sgn_session_id);
is_deeply(
    $result->{errors},
    ['Unknown graft accession: Uniquename cannot be an empty string (\'\')'],
    'empty graft accession has expected store errors'
);
ok(!defined $result->{added_grafts}, 'empty graft accession has no added_grafts');

# =============================================================================
# Empty scion accession (error)
# =============================================================================

$upload_graft_tsv = (
"graft accession\tscion accession\trootstock accession
test_empty_scion\t\ttest_accession2
");
# Verify
$result = graft_upload_verify($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply(
    $result->{errors}, 
    ['test_empty_scion: Scion cannot be an empty string (\'\').','test_empty_scion: Parental scion does not exist in the database ().'],
    'empty scion has expected error'
);
# Upload
$result = graft_upload_store($result->{archived_filename_with_path}, $sgn_session_id);
is_deeply(
    $result->{errors},
    ['test_empty_scion: Scion cannot be an empty string (\'\').','test_empty_scion: Parental scion does not exist in the database ().'],
    'empty scion has expected store errors'
);
ok(!defined $result->{added_grafts}, 'empty scion has no added_grafts');

# =============================================================================
# Empty rootstock accession (allowed)
# =============================================================================

$upload_graft_tsv = (
"graft accession\tscion accession\trootstock accession
test_empty_rootstock\ttest_accession1\t
");
# Verify
$result = graft_upload_verify($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply($result->{'missing_accessions'}, [], 'empty rootstock has no missing_accessions');
is_deeply($result->{'grafts_already_present'}, [], 'empty rootstock has no grafts_already_present');
ok(!defined $result->{errors}, 'empty rootstock has no verify errors');
# Upload
$result = graft_upload_store($result->{archived_filename_with_path}, $sgn_session_id);
@added_grafts = @{$result->{added_grafts}};
ok(!defined $result->{errors}, 'uploading empty rootstock has no store errors');
is($added_grafts[0][0], 'test_empty_rootstock', 'empty rootstock has expected added_grafts');

# =============================================================================
# Graft accesssion already exists (error)
# =============================================================================

$upload_graft_tsv = (
"graft accession\tscion accession\trootstock accession
test_accession3\ttest_accession1\ttest_accession2
");
# Verify
$result = graft_upload_verify($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply(
    $result->{errors}, 
    ['test_accession3: Accession already exists in the database.'],
    'pre-existing graft has expected verify errors'
);
# Upload
$result = graft_upload_store($result->{archived_filename_with_path}, $sgn_session_id);
is_deeply(
    $result->{errors},
    ['test_accession3: Accession already exists in the database.'],
    'uploading pre-existing graft has expected store errors'
);
ok(!defined $result->{added_grafts}, 'uploading pre-existing graft has no added_grafts');

# =============================================================================
# Missing scion in database (error)
# =============================================================================

$upload_graft_tsv = (
"graft accession\tscion accession\trootstock accession
test_missing_scion\tmissing_scion\ttest_accession2
");
# Verify
$result = graft_upload_verify($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply(
    $result->{errors}, 
    ['test_missing_scion: Parental scion does not exist in the database (missing_scion).'],
    'missing scion has expected error'
);
# Upload
$result = graft_upload_store($result->{archived_filename_with_path}, $sgn_session_id);
is_deeply(
    $result->{errors},
    ['test_missing_scion: Parental scion does not exist in the database (missing_scion).'],
    'missing scion has expected store errors'
);
ok(!defined $result->{added_grafts}, 'uploading missing scion has no added_grafts');

# =============================================================================
# Missing rootstock in database (error)
# =============================================================================
$upload_graft_tsv = (
"graft accession\tscion accession\trootstock accession
test_missing_rootstock\ttest_accession1\tmissing_rootstock
");
# Verify
$result = graft_upload_verify($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply(
    $result->{errors}, 
    ['test_missing_rootstock: Parental rootstock does not exist in the database (missing_rootstock).'],
    'missing rootstock has expected verify errors'
);
# Upload
$result = graft_upload_store($result->{archived_filename_with_path}, $sgn_session_id);
is_deeply(
    $result->{errors},
    ['test_missing_rootstock: Parental rootstock does not exist in the database (missing_rootstock).'],
    'missing rootstock has expected store errors'
);
ok(!defined $result->{added_grafts}, 'uploading missing rootstock has no added_grafts');

# =============================================================================
# File contains duplicate graft accessions
# =============================================================================
$upload_graft_tsv = (
"graft accession\tscion accession\trootstock accession
test_duplicate\ttest_accession1\ttest_accession2
test_duplicate\ttest_accession3\ttest_accession4
");
# Verify
$result = graft_upload_verify($file_path, $upload_graft_tsv, $sgn_session_id);
is_deeply(
    $result->{errors}, 
    ['Graft accession appears multiple times: test_duplicate'],
    'duplicate graft accessions have expected verify errors'
);
# Upload
$result = graft_upload_store($result->{archived_filename_with_path}, $sgn_session_id);
is_deeply(
    $result->{errors},
    ['Graft accession appears multiple times: test_duplicate'],
    'duplicate graft accessions have expected store errors'
);
ok(!defined $result->{added_grafts}, 'uploading duplicate grafts has no added_grafts');

# clean up
#
if ( -e $file_path ){
    ok(unlink($file_path), 'delete graft upload file');
}
$f->clean_up_db();

done_testing();
