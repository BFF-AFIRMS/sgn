use strict;
use warnings;

use lib 't/lib';

use Test::More;
use SGN::Test::Fixture;
use SGN::Model::Cvterm;
use CXGN::Trial;
use CXGN::Trial::TrialDesign;
use CXGN::Trial::TrialCreate;

my $f = SGN::Test::Fixture->new();
my $schema = $f->bcs_schema;

my $accession_type_id = SGN::Model::Cvterm->get_cvterm_row($schema, 'accession', 'stock_type')->cvterm_id();
my $family_cvterm = SGN::Model::Cvterm->get_cvterm_row($schema, 'family', 'stock_property');
ok($family_cvterm, 'family stock_property cvterm exists in the fixture database')
    or BAIL_OUT('fixture database is missing the family stock_property cvterm; rebuild it from the current schema');
my $family_type_id = $family_cvterm->cvterm_id();

# Reuse an existing organism so that no row is created in a table that
# clean_up_db does not know how to remove.
my $organism = $schema->resultset('Organism::Organism')->first();
ok($organism, 'an organism exists in the fixture database')
    or BAIL_OUT('fixture database contains no organisms');

# Create a fresh accession, optionally tagged with a family property.
# Returns the uniquename so it can be passed straight to a trial design.
my $add_accession = sub {
    my ($name, $family) = @_;
    my $stock = $schema->resultset('Stock::Stock')->create({
        organism_id => $organism->organism_id,
        name        => $name,
        uniquename  => $name,
        type_id     => $accession_type_id,
    });
    if (defined $family) {
        $schema->resultset('Stock::Stockprop')->create({
            stock_id => $stock->stock_id,
            type_id  => $family_type_id,
            value    => $family,
            rank     => 0,
        });
    }
    return $stock->uniquename;
};

# Build and save a trial from the given accession names, returning the new id.
my $add_trial = sub {
    my ($trial_name, $stock_names, %opts) = @_;
    my $design_type = $opts{design_type} || 'CRD';
    my $reps        = $opts{reps} || 1;

    my $td = CXGN::Trial::TrialDesign->new();
    $td->set_trial_name($trial_name);
    $td->set_stock_list($stock_names);
    $td->set_plot_start_number(1);
    $td->set_plot_number_increment(1);
    $td->set_design_type($design_type);
    if ($design_type eq 'RCBD') {
        $td->set_number_of_blocks($reps);
    } else {
        $td->set_number_of_reps($reps);
    }
    $td->calculate_design();

    my $trial_create = CXGN::Trial::TrialCreate->new({
        chado_schema      => $schema,
        dbh               => $f->dbh,
        owner_id          => 41,
        design            => $td->get_design(),
        program           => 'test',
        trial_year        => '2026',
        trial_description => 'get_trial_family_count test trial',
        trial_location    => 'test_location',
        trial_name        => $trial_name,
        design_type       => $design_type,
        operator          => 'janedoe',
        trial_type        => '',
        trial_stock_type  => 'accession',
    });
    my $save = $trial_create->save_trial();
    ok($save->{trial_id}, "saved trial $trial_name")
        or BAIL_OUT("could not save trial $trial_name: " . ($save->{error} // 'unknown error'));

    return $save->{trial_id};
};

# -----------------------------------------------------------------------------
# One accession per family: each distinct family is counted once
# -----------------------------------------------------------------------------
my @uniq_names = map { $add_accession->("famcount_uniq_$_", "famcount_fam_$_") } (1 .. 3);
my $trial_id = $add_trial->('famcount_uniq_trial', \@uniq_names);
my $trial = CXGN::Trial->new({ bcs_schema => $schema, trial_id => $trial_id });
is($trial->get_trial_family_count(), 3, 'three accessions in three families counts 3');

# -----------------------------------------------------------------------------
# Two accessions sharing one family collapse to a single count
# -----------------------------------------------------------------------------
my @dupe_names = (
    $add_accession->('famcount_dupe_1', 'famcount_shared'),
    $add_accession->('famcount_dupe_2', 'famcount_shared'),
    $add_accession->('famcount_dupe_3', 'famcount_other'),
);
$trial_id = $add_trial->('famcount_dupe_trial', \@dupe_names);
$trial = CXGN::Trial->new({ bcs_schema => $schema, trial_id => $trial_id });
is($trial->get_trial_family_count(), 2, 'two accessions sharing a family collapse to a single count');

# -----------------------------------------------------------------------------
# No family properties at all
# -----------------------------------------------------------------------------
my @none_names = map { $add_accession->("famcount_none_$_", undef) } (1 .. 3);
$trial_id = $add_trial->('famcount_none_trial', \@none_names);
$trial = CXGN::Trial->new({ bcs_schema => $schema, trial_id => $trial_id });
my $no_family_count = $trial->get_trial_family_count();
is($no_family_count, 0, 'trial whose accessions have no family property counts 0');
ok(defined $no_family_count, 'count is a defined value rather than undef');

# -----------------------------------------------------------------------------
# Replication must not inflate the count
# -----------------------------------------------------------------------------
my @rep_names = (
    $add_accession->('famcount_rep_1', 'famcount_rep_fam_1'),
    $add_accession->('famcount_rep_2', 'famcount_rep_fam_1'),
    $add_accession->('famcount_rep_3', 'famcount_rep_fam_2'),
);
$trial_id = $add_trial->('famcount_rep_trial', \@rep_names, design_type => 'RCBD', reps => 2);
$trial = CXGN::Trial->new({ bcs_schema => $schema, trial_id => $trial_id });

# Guard against an empty pass: confirm the trial really does have replicated plots
my $plots = $trial->get_plots();
is(scalar(@$plots), 6, 'RCBD trial with two reps has six plots');
is($trial->get_trial_family_count(), 2, 'six plots from three accessions in two families counts 2');

# -----------------------------------------------------------------------------
# Plant entries must not inflate the count
# -----------------------------------------------------------------------------
$trial->create_plant_entities('2');
$trial = CXGN::Trial->new({ bcs_schema => $schema, trial_id => $trial_id });
my $plants = $trial->get_plants();
is(scalar(@$plants), 12, 'twelve plant entries were created (six plots, two plants each)');
is($trial->get_trial_family_count(), 2, 'plant entries do not inflate the family count');

# -----------------------------------------------------------------------------
# Projects without a field layout
# -----------------------------------------------------------------------------
my $breeding_program_id = $schema->resultset('Project::Project')->find({ name => 'test' })->project_id();
my $non_trial = CXGN::Trial->new({ bcs_schema => $schema, trial_id => $breeding_program_id });
is($non_trial->get_trial_family_count(), 0, 'a project with no field layout returns 0');

$f->clean_up_db();

done_testing();
