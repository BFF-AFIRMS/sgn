use strict;
use warnings;
use lib 't/lib';

use Test::More;
use Data::Dumper;

use SGN::Test::Fixture;
use SGN::Model::Cvterm;
use CXGN::List::Validate;
use CXGN::Phenotypes::ParseUpload;
use CXGN::Phenotypes::StorePhenotypes;

my $f = SGN::Test::Fixture->new();
my $schema = $f->bcs_schema();

#
# Resolving trait synonyms
#
# The phenotyping spreadsheet below labels its trait columns with the synonyms
# "rtwt" and "pltht" rather than with the full trait terms
#
my $fresh_root_weight = SGN::Model::Cvterm->get_cvterm_row_from_trait_name($schema, 'fresh root weight|CO_334:0000012');
ok($fresh_root_weight, 'found fresh root weight by its full trait term');
my $plant_height = SGN::Model::Cvterm->get_cvterm_row_from_trait_name($schema, 'plant height measurement in cm|CO_334:0000018');
ok($plant_height, 'found plant height measurement in cm by its full trait term');

my $rtwt_rows = SGN::Model::Cvterm->get_trait_cvterm_rows_from_synonym($schema, 'rtwt');
is(scalar(@$rtwt_rows), 1, 'synonym rtwt matches exactly one trait');
is($rtwt_rows->[0]->cvterm_id(), $fresh_root_weight->cvterm_id(), 'synonym rtwt matches fresh root weight');

my $pltht_cvterm = SGN::Model::Cvterm->get_cvterm_row_from_trait_name($schema, 'pltht');
ok($pltht_cvterm, 'found trait by synonym pltht');
is($pltht_cvterm->cvterm_id(), $plant_height->cvterm_id(), 'synonym pltht matches plant height measurement in cm');

my $case_insensitive_cvterm = SGN::Model::Cvterm->get_cvterm_row_from_trait_name($schema, 'RtWt');
ok($case_insensitive_cvterm, 'found trait by synonym rtwt given in a different case');
is($case_insensitive_cvterm->cvterm_id(), $fresh_root_weight->cvterm_id(), 'synonyms are matched case insensitively');

ok(!defined(SGN::Model::Cvterm->get_cvterm_row_from_trait_name($schema, 'this is not a trait')), 'an unknown term is not resolved to a trait');

# bcret is a synonym of two different traits, so it cannot be resolved
my $ambiguous_rows = SGN::Model::Cvterm->get_trait_cvterm_rows_from_synonym($schema, 'bcret');
is(scalar(@$ambiguous_rows), 2, 'synonym bcret matches two traits');
ok(!defined(SGN::Model::Cvterm->get_cvterm_row_from_trait_name($schema, 'bcret')), 'an ambiguous synonym is not resolved to a trait');

#
# Trait list validation
#
my $validator = CXGN::List::Validate->new();

my $synonym_validation = $validator->validate($schema, 'traits', ['rtwt', 'pltht']);
is_deeply($synonym_validation->{'missing'}, [], 'synonyms are accepted as valid traits');
is_deeply($synonym_validation->{'ambiguous_synonyms'}, [], 'unambiguous synonyms are not reported as ambiguous');
is(scalar(@{$synonym_validation->{'synonyms'}}), 2, 'synonyms report the trait they match');
is_deeply(
    [ sort map { $_->{'matching_term'} } @{$synonym_validation->{'synonyms'}} ],
    [ 'fresh root weight|CO_334:0000012', 'plant height measurement in cm|CO_334:0000018' ],
    'synonyms report the full name and id of the trait they match'
);

my $ambiguous_validation = $validator->validate($schema, 'traits', ['bcret']);
is_deeply($ambiguous_validation->{'missing'}, [], 'ambiguous synonyms are not reported as missing traits');
is(scalar(@{$ambiguous_validation->{'ambiguous_synonyms'}}), 1, 'ambiguous synonyms are reported as ambiguous');
is($ambiguous_validation->{'ambiguous_synonyms'}->[0]->{'original_term'}, 'bcret', 'ambiguous synonym keeps the term as written in the file');
is_deeply(
    [ sort @{$ambiguous_validation->{'ambiguous_synonyms'}->[0]->{'matching_terms'}} ],
    [ 'beta carotene content ug/g|CO_334:0000095', 'beta carotene retention percentage|CO_334:0000117' ],
    'ambiguous synonym lists the traits it could refer to'
);

my $unknown_validation = $validator->validate($schema, 'traits', ['this is not a trait']);
is_deeply($unknown_validation->{'missing'}, ['this is not a trait'], 'an unknown term is still reported as a missing trait');

#
# Uploading a spreadsheet that uses synonyms as trait headers
#
my $filename = "t/data/trial/upload_phenotypin_spreadsheet_synonyms.csv";
my $parser = CXGN::Phenotypes::ParseUpload->new();
my $validate_file = $parser->validate('phenotype spreadsheet simple generic', $filename, 0, 'plots', $schema);
is($validate_file, 1, 'spreadsheet with synonym trait headers is a valid file');

my $parsed_file = $parser->parse('phenotype spreadsheet simple generic', $filename, 0, 'plots', $schema);
print STDERR Dumper $parsed_file;
is_deeply($parsed_file->{'variables'}, ['pltht', 'rtwt'], 'synonym headers are parsed as trait columns');
is_deeply($parsed_file->{'units'}, ['test_trial21', 'test_trial22'], 'observation units are parsed');

my %phenotype_metadata = (
    archived_file => $filename,
    archived_file_type => 'spreadsheet phenotype file',
    operator => 'janedoe',
    date => '2020-01-01_00:00:00'
);

my $store_phenotypes = CXGN::Phenotypes::StorePhenotypes->new(
    basepath => $f->config->{basepath},
    dbhost => $f->config->{dbhost},
    dbname => $f->config->{dbname},
    dbuser => $f->config->{dbuser},
    dbpass => $f->config->{dbpass},
    temp_file_nd_experiment_id => $f->config->{cluster_shared_tempdir}."/test_temp_nd_experiment_id_delete",
    bcs_schema => $schema,
    metadata_schema => $f->metadata_schema,
    phenome_schema => $f->phenome_schema,
    user_id => 41,
    stock_list => $parsed_file->{'units'},
    trait_list => $parsed_file->{'variables'},
    values_hash => $parsed_file->{'data'},
    has_timestamps => 0,
    overwrite_values => 1,
    metadata_hash => \%phenotype_metadata,
    composable_validation_check_name => $f->config->{composable_validation_check_name}
);

my ($verified_warning, $verified_error) = $store_phenotypes->verify();
ok(!$verified_error, 'upload using trait synonyms is verified') or diag($verified_error);
like($verified_warning, qr/Trait Columns Given By Synonym/, 'verification tells the user that synonyms were used');
like($verified_warning, qr/rtwt = fresh root weight\|CO_334:0000012/, 'verification reports the trait rtwt was matched to');
like($verified_warning, qr/pltht = plant height measurement in cm\|CO_334:0000018/, 'verification reports the trait pltht was matched to');

my ($stored_phenotype_error_msg, $store_success) = $store_phenotypes->store();
ok(!$stored_phenotype_error_msg, 'upload using trait synonyms is stored') or diag($stored_phenotype_error_msg);

# The values must be stored against the trait the synonym refers to
my $get_stored_values = sub {
    my ($stock_name, $cvterm_id) = @_;
    return $schema->storage->dbh()->selectcol_arrayref(
        "SELECT phenotype.value
         FROM phenotype
         JOIN nd_experiment_phenotype USING (phenotype_id)
         JOIN nd_experiment_stock USING (nd_experiment_id)
         JOIN stock USING (stock_id)
         WHERE phenotype.cvalue_id = ? AND stock.uniquename = ?",
        {}, $cvterm_id, $stock_name
    );
};

is_deeply($get_stored_values->('test_trial21', $fresh_root_weight->cvterm_id()), ['91'], 'synonym rtwt stored a value for fresh root weight');
is_deeply($get_stored_values->('test_trial22', $fresh_root_weight->cvterm_id()), ['92'], 'synonym rtwt stored a value for the second plot');
is_deeply($get_stored_values->('test_trial21', $plant_height->cvterm_id()), ['121'], 'synonym pltht stored a value for plant height measurement in cm');
is_deeply($get_stored_values->('test_trial22', $plant_height->cvterm_id()), ['122'], 'synonym pltht stored a value for the second plot');

#
# An ambiguous synonym must not be uploaded
#
my %ambiguous_data = (test_trial21 => { bcret => [['1', '']] });
my $ambiguous_store = CXGN::Phenotypes::StorePhenotypes->new(
    basepath => $f->config->{basepath},
    dbhost => $f->config->{dbhost},
    dbname => $f->config->{dbname},
    dbuser => $f->config->{dbuser},
    dbpass => $f->config->{dbpass},
    temp_file_nd_experiment_id => $f->config->{cluster_shared_tempdir}."/test_temp_nd_experiment_id_delete",
    bcs_schema => $schema,
    metadata_schema => $f->metadata_schema,
    phenome_schema => $f->phenome_schema,
    user_id => 41,
    stock_list => ['test_trial21'],
    trait_list => ['bcret'],
    values_hash => \%ambiguous_data,
    has_timestamps => 0,
    metadata_hash => \%phenotype_metadata,
    composable_validation_check_name => $f->config->{composable_validation_check_name}
);

my ($ambiguous_warning, $ambiguous_error) = $ambiguous_store->verify();
ok($ambiguous_error, 'verification fails when a trait synonym is ambiguous');
like($ambiguous_error, qr/Ambiguous Trait Synonyms/, 'error explains that the trait synonyms are ambiguous');
like($ambiguous_error, qr{Use the full trait term, e\.g\. beta carotene content ug/g\|CO_334:0000095\.}, 'error tells the user to use the full trait term, showing it by example');
like($ambiguous_error, qr{could be.{0,80}beta carotene content ug/g\|CO_334:0000095}, 'error lists the first candidate trait');
like($ambiguous_error, qr{could be.{0,200}beta carotene retention percentage\|CO_334:0000117}, 'error lists the second candidate trait');

#
# A caller that reaches store() without verify() must be refused rather than
# have the ambiguous column silently skipped (guard in create_hash_lookups)
#
my $store_error = '';
eval {
    $ambiguous_store->store();
    1;
};
$store_error = $@ if $@;

ok($store_error, 'store() refuses an ambiguous synonym instead of silently skipping the column');
like($store_error, qr/The trait synonym bcret is ambiguous, it matches more than one trait: beta carotene content ug\/g, beta carotene retention percentage/, 'store() error names the synonym and both candidate traits');
like($store_error, qr{Use the full trait term, e\.g\. beta carotene content ug/g\|CO_334:0000095\.}, 'store() error tells the user to use the full trait term, showing it by example');

done_testing();
