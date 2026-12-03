use strict;
use warnings;

use lib 't/lib';

use Test::More;
use SGN::Test::Fixture;
use SGN::Model::Cvterm;

use Bio::GeneticRelationships::Individual;
use Bio::GeneticRelationships::Pedigree;
use CXGN::Pedigree::AddCrossingtrial;
use CXGN::Pedigree::AddCrosses;
use CXGN::Pedigree::AddFamilyNames;
use CXGN::Pedigree::AddProgeny;
use CXGN::Trial;
use CXGN::Trial::TrialDesign;
use CXGN::Trial::TrialCreate;
use CXGN::Trial::TrialLayoutSearch;

my $f = SGN::Test::Fixture->new();
my $schema = $f->bcs_schema;
my $dbh = $f->dbh;
my $phenome_schema = $f->phenome_schema();

my $breeding_program_name = 'test';
my $breeding_program_id = $schema->resultset('Project::Project')->find({ name => $breeding_program_name })->project_id();
my $location_name = 'test_location';
my $location_id = $schema->resultset('NaturalDiversity::NdGeolocation')->find({ description => $location_name })->nd_geolocation_id();

my $family_name_type_id = SGN::Model::Cvterm->get_cvterm_row($schema, 'family_name', 'stock_type')->cvterm_id();
my $cross_member_of_type_id = SGN::Model::Cvterm->get_cvterm_row($schema, 'cross_member_of', 'stock_relationship')->cvterm_id();
ok($family_name_type_id, 'family_name stock type cvterm exists in the fixture database');

# -----------------------------------------------------------------------------
# Build a real family lineage: crossing trial -> crosses -> family names ->
# progeny. Same setup as t/unit_fixture/CXGN/Trial/TrialSeedlots.t, because
# get_trial_family_count() counts the family_name stock the fieldmap reports,
# not an accession level "family" stock property.
# -----------------------------------------------------------------------------

my $crossing_trial_name = 'famcount_crossing_trial';
my $add_crossingtrial = CXGN::Pedigree::AddCrossingtrial->new({
    chado_schema        => $schema,
    dbh                 => $dbh,
    breeding_program_id => $breeding_program_id,
    year                => '2026',
    crossingtrial_name  => $crossing_trial_name,
    project_description => 'crossing trial for the get_trial_family_count test',
    nd_geolocation_id   => $location_id,
    owner_id            => 41,
});
ok($add_crossingtrial->save_crossingtrial(), 'create crossing trial');

my $crossing_trial_id = $schema->resultset('Project::Project')->find({ name => $crossing_trial_name })->project_id();

my $female_parent = Bio::GeneticRelationships::Individual->new(name => 'test_accession1');
my $male_parent = Bio::GeneticRelationships::Individual->new(name => 'test_accession2');

my @cross_names = ('famcount_cross_1', 'famcount_cross_2');
my @crosses = map {
    Bio::GeneticRelationships::Pedigree->new(
        name          => $_,
        cross_type    => 'biparental',
        female_parent => $female_parent,
        male_parent   => $male_parent,
    )
} @cross_names;

my $add_cross = CXGN::Pedigree::AddCrosses->new({
    chado_schema      => $schema,
    phenome_schema    => $phenome_schema,
    dbh               => $dbh,
    crossing_trial_id => $crossing_trial_id,
    crosses           => \@crosses,
    user_id           => 41,
});
ok($add_cross->add_crosses(), 'add crosses to the crossing trial');

# One family per cross, each created from its own cross with the same parents
my @family_names = ('famcount_family_1', 'famcount_family_2');
for my $i (0 .. $#family_names) {
    my $family_name_add = CXGN::Pedigree::AddFamilyNames->new({
        chado_schema   => $schema,
        phenome_schema => $phenome_schema,
        dbh            => $dbh,
        cross_name     => $cross_names[$i],
        family_name    => $family_names[$i],
        owner_name     => 'janedoe',
        family_type    => 'same_parents',
    });
    my $family_result = $family_name_add->add_family_name();
    ok(!$family_result->{error}, "create family name $family_names[$i]")
        or diag('error: ' . $family_result->{error});
}

for my $family_name (@family_names) {
    my $family_stock = $schema->resultset('Stock::Stock')->find({
        uniquename => $family_name,
        type_id    => $family_name_type_id,
    });
    ok($family_stock, "family name $family_name was stored as a family_name stock");
}

# Two progeny from the first cross, one from the second, so the progeny trial
# below covers three accessions spread over two families.
my %progeny_by_cross = (
    'famcount_cross_1' => [ 'famcount_progeny_1', 'famcount_progeny_2' ],
    'famcount_cross_2' => [ 'famcount_progeny_3' ],
);
for my $cross_name (sort keys %progeny_by_cross) {
    my $add_progeny = CXGN::Pedigree::AddProgeny->new({
        chado_schema   => $schema,
        phenome_schema => $phenome_schema,
        owner_name     => 'janedoe',
        dbh            => $dbh,
        cross_name     => $cross_name,
        progeny_names  => $progeny_by_cross{$cross_name},
    });
    ok($add_progeny->add_progeny(), "add progeny to $cross_name");
}

my @progeny_names = map { @{$progeny_by_cross{$_}} } sort keys %progeny_by_cross;

# -----------------------------------------------------------------------------
# Helpers: create a trial from a list of stock names
# -----------------------------------------------------------------------------

my $add_trial = sub {
    my ($trial_name, $stock_names, $trial_stock_type, $reps) = @_;
    $trial_stock_type ||= 'accession';
    $reps             ||= 1;

    my $design_type = $reps > 1 ? 'RCBD' : 'CRD';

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
        dbh               => $dbh,
        owner_id          => 41,
        operator          => 'janedoe',
        design            => $td->get_design(),
        design_type       => $design_type,
        program           => $breeding_program_name,
        trial_year        => '2026',
        trial_description => 'get_trial_family_count test trial',
        trial_location    => $location_name,
        trial_name        => $trial_name,
        trial_stock_type  => $trial_stock_type,
    });
    my $save = $trial_create->save_trial();
    ok($save->{trial_id}, "saved trial $trial_name")
        or BAIL_OUT("could not save trial $trial_name: " . ($save->{error} // 'unknown error'));

    return $save->{trial_id};
};

my $load_trial = sub {
    return CXGN::Trial->new({ bcs_schema => $schema, trial_id => shift });
};

# The reported count must agree with the families the fieldmap exposes for the
# same plots, since CXGN::Trial::TrialLayoutSearch is what feeds the fieldmap.
my $is_consistent_with_fieldmap = sub {
    my ($trial, $description) = @_;
    my $layout_search = CXGN::Trial::TrialLayoutSearch->new({
        bcs_schema => $schema,
        data_level => 'plot',
        trial_list => [ $trial->get_trial_id() ],
    });
    my ($plots) = $layout_search->search();
    my %fieldmap_families = map { $_->{family_stock_id} => 1 } grep { $_->{family_stock_id} } @$plots;
    is($trial->get_trial_family_count(), scalar(keys %fieldmap_families), $description);
};

# -----------------------------------------------------------------------------
# Trial planted with family names, replicated
# -----------------------------------------------------------------------------
my $family_trial = $load_trial->($add_trial->('famcount_family_trial', \@family_names, 'family_name', 2));
is(scalar(@{$family_trial->get_plots()}), 4, 'family trial has four plots (two families, two reps)');
is($family_trial->get_trial_family_count(), 2, 'two replicated family names count 2');
$is_consistent_with_fieldmap->($family_trial, 'family trial count matches the family ids the fieldmap reports');

# -----------------------------------------------------------------------------
# A family_name that is a member of no cross must still count. This is how
# t/unit_fixture/CXGN/Trial/TrialForCrossesFamilyNames.t creates its families:
# only family_name_for_trial1 is ever linked to a cross, and the trial is then
# planted with all of them. Deriving families from cross membership alone would
# report 0 for such a trial.
# -----------------------------------------------------------------------------
my $unlinked_family_name = 'famcount_family_unlinked';
my $unlinked_family = $schema->resultset('Stock::Stock')->create({
    uniquename  => $unlinked_family_name,
    name        => $unlinked_family_name,
    type_id     => $family_name_type_id,
    organism_id => $schema->resultset('Organism::Organism')->first()->organism_id(),
});
ok($unlinked_family, "created $unlinked_family_name as a family_name stock");
is(
    $schema->resultset('Stock::StockRelationship')->search({
        subject_id => $unlinked_family->stock_id(),
        type_id    => $cross_member_of_type_id,
    })->count(),
    0,
    "$unlinked_family_name is a member of no cross"
);

my $unlinked_family_trial = $load_trial->($add_trial->('famcount_unlinked_family_trial', [ $family_names[0], $unlinked_family_name ], 'family_name'));
is(scalar(@{$unlinked_family_trial->get_plots()}), 2, 'unlinked family trial has two plots');
is($unlinked_family_trial->get_trial_family_count(), 2, 'a family_name with no cross member still counts');
$is_consistent_with_fieldmap->($unlinked_family_trial, 'unlinked family count matches the family ids the fieldmap reports');

# -----------------------------------------------------------------------------
# Trial planted with progeny accessions that descend from crosses in two families
# -----------------------------------------------------------------------------
my $progeny_trial = $load_trial->($add_trial->('famcount_progeny_trial', \@progeny_names));
is(scalar(@{$progeny_trial->get_plots()}), 3, 'progeny trial has three plots');
is($progeny_trial->get_trial_family_count(), 2, 'three progeny descending from two crosses in two families count 2');
$is_consistent_with_fieldmap->($progeny_trial, 'progeny trial count matches the family ids the fieldmap reports');

# -----------------------------------------------------------------------------
# Accession with no family lineage at all
# -----------------------------------------------------------------------------
my $no_family_trial = $load_trial->($add_trial->('famcount_no_family_trial', ['test_accession3']));
is($no_family_trial->get_trial_family_count(), 0, 'an accession without a family lineage counts 0');

# -----------------------------------------------------------------------------
# Plant entries must not inflate the count
# -----------------------------------------------------------------------------
$progeny_trial->create_plant_entities('2');
my $progeny_trial_with_plants = $load_trial->($progeny_trial->get_trial_id());
is(scalar(@{$progeny_trial_with_plants->get_plants()}), 6, 'six plant entries were created (three plots, two plants each)');
is($progeny_trial_with_plants->get_trial_family_count(), 2, 'plant entries do not inflate the family count');

# -----------------------------------------------------------------------------
# Projects without a field layout
# -----------------------------------------------------------------------------
my $non_trial = CXGN::Trial->new({ bcs_schema => $schema, trial_id => $breeding_program_id });
is($non_trial->get_trial_family_count(), 0, 'a project without a field layout returns 0');

$f->clean_up_db();

done_testing();
