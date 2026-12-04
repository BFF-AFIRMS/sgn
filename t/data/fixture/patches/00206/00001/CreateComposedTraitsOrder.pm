#!/usr/bin/env perl


=head1 NAME

CreateComposedTraitsOrder.pm

=head1 SYNOPSIS

mx-run CreateComposedTraitsOrder [options] -H hostname -D dbname -u username [-F]

this is a subclass of L<CXGN::Metadata::Dbpatch>
see the perldoc of parent class for more details.

=head1 DESCRIPTION

This patch adds extra composed traits using the time ontology for ordering.

=head1 AUTHOR

Katherine Eaton

=head1 COPYRIGHT & LICENSE

Copyright 2026 University of Alberta

This program is free software; you can redistribute it and/or modify
it under the same terms as Perl itself.

=cut


package CreateComposedTraitsOrder;

use Moose;
use Bio::Chado::Schema;
use CXGN::Onto;
use CXGN::Trait;
use CXGN::Trait::Treatment;
extends 'CXGN::Metadata::Dbpatch';


has '+description' => ( default => <<'' );
This patch adds extra composed traits using the time ontology for ordering.


sub patch {
    my $self=shift;

    print STDOUT "Executing the patch:\n " .   $self->name . ".\n\nDescription:\n  ".  $self->description . ".\n\nExecuted by:\n " .  $self->username . " .";

    print STDOUT "\nChecking if this db_patch was executed before or if previous db_patches have been executed.\n";

    my $schema = Bio::Chado::Schema->connect( sub { $self->dbh->clone } );

    # -----------------------------------------------------------------------------
    # Create composed traits and treatments with time ontology

    my $weight_id = $schema->resultset('Cv::Cvterm')->find({name => 'weight of mashed cassava cake in kg'})->cvterm_id();
    my $root_color_id = $schema->resultset('Cv::Cvterm')->find({name => 'root color'})->cvterm_id();
    my $cm_id = $schema->resultset('Cv::Cvterm')->find({name => 'cm'})->cvterm_id();
    my $year_5_id = $schema->resultset('Cv::Cvterm')->find({name => 'year 5'})->cvterm_id();
    my $year_10_id = $schema->resultset('Cv::Cvterm')->find({name => 'year 10'})->cvterm_id();
    my $month_2_id = $schema->resultset('Cv::Cvterm')->find({name => 'month 2'})->cvterm_id();
    my $week_5_id = $schema->resultset('Cv::Cvterm')->find({name => 'week 5'})->cvterm_id();

    my $new_trait_names = {
        'root color|year 10' => "$root_color_id,$year_10_id,$cm_id",    
        'root color|year 10|week 5' => "$root_color_id,$year_10_id,$week_5_id,$cm_id",
        'root color|year 10|month 2' => "$root_color_id,$year_10_id,$month_2_id,$cm_id",
        'root color|year 5' => "$root_color_id,$year_5_id,$cm_id",
        'weight of mashed cassava cake in kg|year 10' => "$weight_id,$year_10_id",
        'weight of mashed cassava cake in kg|year 5' => "$weight_id,$year_5_id",
    };

    # Create composed traits
    my $onto = CXGN::Onto->new( { schema => $schema } );
    $onto->store_composed_term($new_trait_names, 'trait');
    my @trait_ids = map { $schema->resultset('Cv::Cvterm')->find({name => $_})->cvterm_id(); } keys %$new_trait_names;
    my @new_traits = map { CXGN::Trait->new({bcs_schema=>$schema, cvterm_id=>$_}) } @trait_ids;
    my @trait_display_names = map { $_->display_name() } @new_traits;

    # Create treatment
    my $treatment = CXGN::Trait::Treatment->new({
        bcs_schema => $schema,
        definition => 'A treatment to test trait sorting',
        name => 'watered',
        format => 'boolean'
    });

    my $exp_treatment_root_term = 'Experimental treatment ontology|EXPERIMENT_TREATMENT:0000000';
    $treatment->store($exp_treatment_root_term);
    my $treatment_id = $schema->resultset('Cv::Cvterm')->find({name => $treatment->name()})->cvterm_id();

    # Create synonym
    my $treatment_cvterm = $schema->resultset('Cv::Cvterm')->find({cvterm_id => $treatment_id});
    $treatment_cvterm->add_synonym('Wt');

    push(@trait_ids, $treatment_id);
    push(@trait_display_names, $treatment->display_name());

    # Create composed treatments
    my $new_treatment_names = {
        'watered|week 5' => "$treatment_id,$week_5_id",
        'watered|month 2' => "$treatment_id,$month_2_id",
    };
    $onto->store_composed_term($new_treatment_names, 'experiment_treatment');

    print "You're done!\n";
}


####
1; #
####
