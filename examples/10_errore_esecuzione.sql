/* ================================================================================
   Scopo        : Esecuzione di Insert_Data_1 con un valore NULL: errore 515 gestito
                  dal CATCH (rollback, messaggio formattato, mail, rilancio con THROW)
   Database     : quello in cui sono stati eseguiti gli script di install/
   Prerequisiti : script di install/ eseguiti in ordine
   Effetti      : Nessuno: l'inserimento fallisce e la transazione viene annullata
   ================================================================================ */
EXEC Insert_Data_1 @P_a = 9, @P_b = NULL, @InvioMail = 1

-- Risultato atteso, verificato in esecuzione (su un'istanza in un'altra lingua cambia solo il testo dei messaggi):
/*
	-- Mail (stampata con PRINT)
		Riscontrato un errore nel processo.
		Nome Object: Insert_Data
		Data e Ora dell'Errore: <data e ora dell'esecuzione>
		Passaggio Job: Exec_Insert_Data_1
		Istanza: XXX.XXX.XX.XXX
		* [Insert_Data_1], Line 13. Error_nr. 515: Cannot insert the value NULL into column 'b', table '<database>.dbo.tabella_test'; column does not allow nulls. INSERT fails.

	-- Messages
		Msg 515, Level 16, State 2, Procedure Insert_Data_1, Line 13
		Cannot insert the value NULL into column 'b', table '<database>.dbo.tabella_test'; column does not allow nulls. INSERT fails.
*/

-- L'errore rilanciato con THROW, con XACT_ABORT attivo, interrompe anche il batch del chiamante:
-- la verifica va in un batch separato, altrimenti non verrebbe eseguita.
GO

-- Verifica: nessuna riga inserita (risultato atteso: Righe = 0)
SELECT Righe = COUNT(*) FROM dbo.tabella_test;
