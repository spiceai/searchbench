-- Q01 task=count filter=term freq=hi
SELECT count(*) FROM otel_logs WHERE text_match("Body", 'error')
-- Q02 task=count filter=term freq=lo
SELECT count(*) FROM otel_logs WHERE text_match("Body", 'payment')
-- Q03 task=count filter=and freq=hi (AND, 2 tokens)
SELECT count(*) FROM otel_logs WHERE text_match("Body", '+failed +order')
-- Q04 task=count filter=and freq=hi (AND, 4 tokens)
SELECT count(*) FROM otel_logs WHERE text_match("Body", '+failed +charge +card +cache')
-- Q05 task=count filter=and freq=lo (AND, 8 tokens)
SELECT count(*) FROM otel_logs WHERE text_match("Body", '+failed +send +order +confirmation +email +service +expected +post')
-- Q06 task=count filter=or freq=hi (OR, 2 tokens)
SELECT count(*) FROM otel_logs WHERE text_match("Body", '+(error failed)')
-- Q07 task=count filter=or freq=hi (OR, 4 tokens)
SELECT count(*) FROM otel_logs WHERE text_match("Body", '+(connection request conversion post)')
-- Q08 task=count filter=or freq=mid (OR, 8 tokens)
SELECT count(*) FROM otel_logs WHERE text_match("Body", '+(payment exception refused send confirmation email expected deadline)')
-- Q09 task=count filter=or,minmatch freq=hi (>=2 of 4)
SELECT count(*) FROM otel_logs WHERE text_match("Body", '(+error +failed) (+error +charge) (+error +cache) (+failed +charge) (+failed +cache) (+charge +cache)')
-- Q10 task=count filter=phrase freq=mid (phrase, 2 tokens)
SELECT count(*) FROM otel_logs WHERE text_match("Body", '"place order"')
-- Q11 task=count filter=phrase freq=mid (phrase, 4 tokens)
SELECT count(*) FROM otel_logs WHERE text_match("Body", '"failed to place order"')
-- Q12 task=count filter=phrase freq=lo (phrase, 8 tokens)
SELECT count(*) FROM otel_logs WHERE text_match("Body", '"post to email service expected 200 got 500"')
-- Q14 task=count filter=phrase,or freq=hi (phrase OR term)
SELECT count(*) FROM otel_logs WHERE text_match("Body", '"failed to place order" charge')
-- Q15 task=count filter=phrase,and freq=mid (phrase AND term)
SELECT count(*) FROM otel_logs WHERE text_match("Body", '+"failed to place order" +charge')
-- Q16 task=count filter=regexp freq=hi (charg.*)
SELECT count(*) FROM otel_logs WHERE text_match("Body", 'Body:/charg.*/')
-- Q17 task=count filter=regexp freq=hi (ord.*)
SELECT count(*) FROM otel_logs WHERE text_match("Body", 'Body:/ord.*/')
-- Q18 task=count filter=regexp freq=mid (conn.*)
SELECT count(*) FROM otel_logs WHERE text_match("Body", 'Body:/conn.*/')
-- Q19 task=count filter=regexp freq=hi (single-char wildcard mid: c.che -> cache)
SELECT count(*) FROM otel_logs WHERE text_match("Body", 'Body:/c.che/')
-- Q20 task=count filter=prefix freq=mid (conn)
SELECT count(*) FROM otel_logs WHERE text_match("Body", 'Body:/conn.*/')
-- Q21 task=count filter=prefix freq=hi (charg)
SELECT count(*) FROM otel_logs WHERE text_match("Body", 'Body:/charg.*/')
-- Q25 task=count filter=like freq=mid (prefix wildcard conn%)
SELECT count(*) FROM otel_logs WHERE text_match("Body", 'Body:/conn.*/')
-- Q26 task=count filter=like freq=hi (suffix wildcard %tion)
SELECT count(*) FROM otel_logs WHERE text_match("Body", 'Body:/.*tion/')
-- Q27 task=count filter=like freq=mid (middle wildcard %nnec%)
SELECT count(*) FROM otel_logs WHERE text_match("Body", 'Body:/.*nnec.*/')
-- Q28 task=count filter=and,negation freq=hi (error but NOT cache)
SELECT count(*) FROM otel_logs WHERE text_match("Body", '+error -cache')
-- Q29 task=count filter=or,negation freq=hi (error/failed, excluding charge)
SELECT count(*) FROM otel_logs WHERE text_match("Body", '+(error failed) -charge')
-- Q30 task=count filter=term,window freq=hi (term + Timestamp BETWEEN 6h)
SELECT count(*) FROM otel_logs WHERE text_match("Body", 'error') AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 06:00:00'
-- Q31 task=count filter=and,window freq=hi (term + service + Timestamp BETWEEN 6h)
SELECT count(*) FROM otel_logs WHERE text_match("Body", 'failed') AND "ServiceName" = 'frontend' AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 06:00:00'
-- Q32 task=count filter=or,window freq=mid (8-token OR within a BETWEEN 6h window)
SELECT count(*) FROM otel_logs WHERE text_match("Body", '+(payment exception refused send confirmation email expected deadline)') AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 06:00:00'
-- Q54 task=group_by filter=or freq=hi (key=SeverityText, ordered)
SELECT "SeverityText", count(*) AS cnt FROM otel_logs WHERE text_match("Body", '+(error failed)') GROUP BY "SeverityText" ORDER BY cnt DESC
-- Q55 task=group_by filter=term freq=hi (key=SeverityText, ordered)
SELECT "SeverityText", count(*) AS cnt FROM otel_logs WHERE text_match("Body", 'charge') GROUP BY "SeverityText" ORDER BY cnt DESC
-- Q56 task=group_by filter=and freq=hi (key=SeverityText, NO order by)
SELECT "SeverityText", count(*) AS cnt FROM otel_logs WHERE text_match("Body", '+failed +order') GROUP BY "SeverityText"
-- Q57 task=group_by filter=or freq=hi (key=ScopeName, top 20 ordered)
SELECT "ScopeName", count(*) AS cnt FROM otel_logs WHERE text_match("Body", '+(error failed)') GROUP BY "ScopeName" ORDER BY cnt DESC LIMIT 20
-- Q58 task=group_by filter=regexp freq=hi (key=ScopeName)
SELECT "ScopeName", count(*) AS cnt FROM otel_logs WHERE text_match("Body", 'Body:/charg.*/') GROUP BY "ScopeName" ORDER BY cnt DESC LIMIT 20
-- Q60 task=group_by filter=or freq=hi (key=ScopeName, NO order by)
SELECT "ScopeName", count(*) AS cnt FROM otel_logs WHERE text_match("Body", '+(error failed)') GROUP BY "ScopeName"
-- Q61 task=group_by filter=term freq=hi (key=minute)
SELECT date_trunc('minute', "Timestamp") AS minute, count(*) AS cnt FROM otel_logs WHERE text_match("Body", 'error') GROUP BY minute ORDER BY minute
-- Q62 task=group_by filter=and freq=hi (key=minute)
SELECT date_trunc('minute', "Timestamp") AS minute, count(*) AS cnt FROM otel_logs WHERE text_match("Body", '+failed +order') GROUP BY minute ORDER BY minute
-- Q63 task=group_by filter=phrase freq=mid (key=minute)
SELECT date_trunc('minute', "Timestamp") AS minute, count(*) AS cnt FROM otel_logs WHERE text_match("Body", '"failed to place order"') GROUP BY minute ORDER BY minute
-- Q64 task=group_by filter=or freq=hi (key=minute)
SELECT date_trunc('minute', "Timestamp") AS minute, count(*) AS cnt FROM otel_logs WHERE text_match("Body", '+(error failed charge)') GROUP BY minute ORDER BY minute
-- Q65 task=group_by filter=term freq=hi (key=minute, NO order by)
SELECT date_trunc('minute', "Timestamp") AS minute, count(*) AS cnt FROM otel_logs WHERE text_match("Body", 'error') GROUP BY minute
-- Q66 task=group_by filter=and freq=hi (key=SeverityText, Body term + indexed service)
SELECT "SeverityText", count(*) AS cnt FROM otel_logs WHERE text_match("Body", 'failed') AND "ServiceName" = 'frontend' GROUP BY "SeverityText" ORDER BY cnt DESC
-- Q67 task=group_by filter=or freq=hi (two keys: SeverityText, ScopeName)
SELECT "SeverityText", "ScopeName", count(*) AS cnt FROM otel_logs WHERE text_match("Body", '+(error failed)') GROUP BY "SeverityText", "ScopeName" ORDER BY cnt DESC LIMIT 20
-- Q68 task=recent filter=and,window freq=hi (recent failed-order logs from checkout)
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE text_match("Body", '+failed +order') AND "ServiceName" = 'checkout' AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 00:30:00' ORDER BY "Timestamp" DESC LIMIT 100
-- Q69 task=recent filter=or,window freq=hi (recent error/failed/charge, severity>=warn)
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE text_match("Body", '+(error failed charge)') AND "SeverityNumber" >= 13 AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 00:30:00' ORDER BY "Timestamp" DESC LIMIT 100
-- Q70 task=recent filter=term,window freq=hi (recent error logs in a 6h window)
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE text_match("Body", 'error') AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 06:00:00' ORDER BY "Timestamp" DESC LIMIT 100
-- Q71 task=recent filter=phrase,window freq=mid (recent 'failed to place order')
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE text_match("Body", '"failed to place order"') AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 06:00:00' ORDER BY "Timestamp" DESC LIMIT 100
-- Q72 task=recent filter=and,window freq=hi (recent payment charges)
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE text_match("Body", 'charge') AND "ServiceName" = 'payment' AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 00:30:00' ORDER BY "Timestamp" DESC LIMIT 100
-- Q73 task=recent filter=window (pure time-series tail: recent cart logs, no text search)
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE "ServiceName" = 'cart' AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 00:30:00' ORDER BY "Timestamp" DESC LIMIT 100
-- Q74 task=recent filter=regexp,window freq=hi (recent charg* logs in a 6h window)
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE text_match("Body", 'Body:/charg.*/') AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 06:00:00' ORDER BY "Timestamp" DESC LIMIT 100
-- Q75 task=recent filter=or,window freq=mid (recent connection/request/conversion logs)
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE text_match("Body", '+(connection request conversion)') AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 00:30:00' ORDER BY "Timestamp" DESC LIMIT 100
-- Q76 task=recent filter=and,window freq=hi (checkout failed&order, NO order by)
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE text_match("Body", '+failed +order') AND "ServiceName" = 'checkout' AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 00:30:00' LIMIT 100
-- Q77 task=recent filter=or,window freq=hi (error/failed/charge sev>=warn, NO order by)
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE text_match("Body", '+(error failed charge)') AND "SeverityNumber" >= 13 AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 00:30:00' LIMIT 100
-- Q78 task=recent filter=term,window freq=hi (error 6h, NO order by)
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE text_match("Body", 'error') AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 06:00:00' LIMIT 100
-- Q79 task=recent filter=phrase,window freq=mid (failed to place order 6h, NO order by)
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE text_match("Body", '"failed to place order"') AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 06:00:00' LIMIT 100
-- Q80 task=recent filter=and,window freq=hi (payment charges, NO order by)
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE text_match("Body", 'charge') AND "ServiceName" = 'payment' AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 00:30:00' LIMIT 100
-- Q81 task=recent filter=window (cart tail, NO order by, no text search)
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE "ServiceName" = 'cart' AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 00:30:00' LIMIT 100
-- Q82 task=recent filter=regexp,window freq=hi (charg.* 6h, NO order by)
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE text_match("Body", 'Body:/charg.*/') AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 06:00:00' LIMIT 100
-- Q83 task=recent filter=or,window freq=mid (connection/request/conversion, NO order by)
SELECT "Timestamp", "ServiceName", "SeverityText", "Body" FROM otel_logs WHERE text_match("Body", '+(connection request conversion)') AND "Timestamp" BETWEEN '2025-09-23 00:00:00' AND '2025-09-23 00:30:00' LIMIT 100
