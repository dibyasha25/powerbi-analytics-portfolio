import sys, duckdb
con = duckdb.connect()
con.execute(open("sql/01_clean_and_rfm.sql", encoding="utf-8").read())
for q in sys.argv[1:]:
    print(con.sql(q).df().to_string())
