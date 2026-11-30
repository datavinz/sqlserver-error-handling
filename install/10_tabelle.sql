/* ================================================================================
   Scopo        : Tabella usata dalle procedure di esempio
   Database     : quello selezionato da chi esegue lo script (nessun database dedicato, nessun USE)
   Prerequisiti : un database di prova selezionato, con permesso di creare tabelle
   Effetti      : Crea dbo.tabella_test se non esiste
   ================================================================================ */
IF OBJECT_ID('dbo.tabella_test', 'U') IS NULL
BEGIN
	CREATE TABLE tabella_test
		(
			a int NOT NULL,
			b int NOT NULL,
			CONSTRAINT pk_sometable PRIMARY KEY(a, b)
		);
END;
GO
