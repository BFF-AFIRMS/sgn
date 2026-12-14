#!/usr/bin/env perl

=head1 NAME

AddCascadeDeleteToStockImageStockFk.pm

=head1 SYNOPSIS

mx-run AddCascadeDeleteToStockImageStockFk [options] -H hostname -D dbname -u username [-F]

this is a subclass of L<CXGN::Metadata::Dbpatch>
see the perldoc of parent class for more details.

=head1 DESCRIPTION

Adds ON DELETE CASCADE to the phenome.stock_image foreign key that references
stock, so that deleting a stock also removes the rows linking it to its images.

Every other foreign key referencing stock that a stock can be removed alongside
already cascades; this one did not, so a stock with an attached image could not
be deleted without first deleting its stock_image rows by hand. That made
deleting an image-carrying plot fail with a foreign key violation.

=head1 AUTHOR

Seth Traverse <setraver@ualberta.ca>

=head1 COPYRIGHT & LICENSE

Copyright 2026 University of Alberta

This program is free software; you can redistribute it and/or modify
it under the same terms as Perl itself.

=cut

package AddCascadeDeleteToStockImageStockFk;

use Moose;
extends 'CXGN::Metadata::Dbpatch';

has '+description' => ( default => 'Adds ON DELETE CASCADE to the phenome.stock_image foreign key referencing stock' );

has '+prereq' => (
    default => sub {
        [],
    },
  );

sub patch {
    my $self=shift;

    print STDOUT "Executing the patch:\n " .   $self->name . ".\n\nDescription:\n  ".  $self->description . ".\n\nExecuted by:\n " .  $self->username . " .";

    print STDOUT "\nChecking if this db_patch was executed before or if previous db_patches have been executed.\n";

    print STDOUT "\nExecuting the SQL commands.\n";

    $self->dbh->do(<<EOSQL);

BEGIN;

ALTER TABLE phenome.stock_image DROP CONSTRAINT IF EXISTS stock_image_stock_id_fkey;
ALTER TABLE phenome.stock_image ADD CONSTRAINT stock_image_stock_id_fkey
    FOREIGN KEY (stock_id)
    REFERENCES stock(stock_id)
    ON DELETE CASCADE;

COMMIT;

EOSQL

print "You're done!\n";
}

####
1; #
####
