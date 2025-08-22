#1.List the different dtypes of columns in table “ball_by_ball” (using information schema)
SELECT COLUMN_NAME,DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME='Ball_by_Ball';
#2.What is the total number of runs scored in 1st season by RCB (bonus: also include the extra runs using the extra runs table)
SELECT
	SUM(b.Runs_Scored + e.Extra_Runs) AS Total_Runs
FROM 
	ball_by_ball b 
JOIN matches m ON b.Match_Id=m.Match_Id
LEFT JOIN extra_runs e ON b.Match_Id = e.Match_Id
WHERE m.Season_Id = (SELECT MIN(Season_Id) FROM Matches) 
AND b.Team_Batting = (select Team_Id FROM team WHERE Team_Name = 'Royal Challengers Bangalore');
#3.How many players were more than the age of 25 during season 2014?
SELECT COUNT(*) AS Players_Above_25
FROM Player
WHERE TIMESTAMPDIFF(YEAR, DOB, '2014-01-01') > 25;
#4. How many matches did RCB win in 2013? 
SELECT COUNT(*) AS Matches_Won_RCB 
FROM Matches
WHERE YEAR(Match_Date) = 2013
AND Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore');
#5 List the top 10 players according to their strike rate in the last 4 seasons
SELECT p.Player_Name, 
       b.Striker, 
       (SUM(b.Runs_Scored) * 100.0 / COUNT(b.Ball_Id)) AS Strike_Rate
FROM Ball_by_Ball b
JOIN Player p ON b.Striker = p.Player_Id  -- Joining to get player names
WHERE b.Match_Id IN (
    SELECT Match_Id FROM Matches WHERE Season_Id >= (SELECT MAX(Season_Id) - 4 FROM Matches)
)
GROUP BY p.Player_Name, b.Striker
ORDER BY Strike_Rate DESC
LIMIT 10;
#6. What are the average runs scored by each batsman considering all the seasons?
SELECT p.Player_Name, 
       b.Striker, 
       AVG(b.total_match_runs) AS Avg_Runs_Per_Match
FROM (
    SELECT Striker, Match_Id, SUM(Runs_Scored) AS total_match_runs
    FROM Ball_by_Ball
    GROUP BY Striker, Match_Id
) AS b
JOIN Player p ON b.Striker = p.Player_Id 
GROUP BY p.Player_Name, b.Striker
ORDER BY Avg_Runs_Per_Match DESC;
#7 What are the average wickets taken by each bowler considering all the seasons?
SELECT p.Player_Name, 
       b.Bowler, 
       SUM(CASE WHEN w.Kind_Out IS NOT NULL THEN 1 ELSE 0 END) / COUNT(DISTINCT b.Match_Id) AS Avg_Wickets_Per_Match
FROM Ball_by_Ball b
JOIN Wicket_Taken w 
    ON b.Match_Id = w.Match_Id 
    AND b.Over_Id = w.Over_Id 
    AND b.Ball_Id = w.Ball_Id 
    AND b.Innings_No = w.Innings_No  
JOIN Matches m ON b.Match_Id = m.Match_Id
JOIN Player p ON b.Bowler = p.Player_Id  
GROUP BY p.Player_Name, b.Bowler
ORDER BY Avg_Wickets_Per_Match DESC;
#8 List all the players who have average runs scored greater than the overall average and who have taken wickets greater than the overall average
WITH PlayerRuns AS (
    SELECT a.Striker AS Player_Id, 
           AVG(a.total_match_runs) AS Avg_Runs
    FROM (
        SELECT Striker, Match_Id, SUM(Runs_Scored) AS total_match_runs
        FROM Ball_by_Ball
        GROUP BY Striker, Match_Id
    ) AS a
    GROUP BY a.Striker
),
PlayerWickets AS (
    SELECT Bowler AS Player_Id, 
           AVG(wickets_per_match) AS Avg_Wickets
    FROM (
        SELECT b.Bowler, b.Match_Id, COUNT(wt.Player_Out) AS wickets_per_match
        FROM Ball_by_Ball b
        JOIN Wicket_Taken wt 
        ON b.Match_Id = wt.Match_Id 
        AND b.Over_Id = wt.Over_Id 
        AND b.Ball_Id = wt.Ball_Id 
        AND b.Innings_No = wt.Innings_No
        GROUP BY b.Bowler, b.Match_Id
    ) AS MatchWickets
    GROUP BY Bowler
),
OverallAverages AS (
    SELECT (SELECT AVG(Avg_Runs) FROM PlayerRuns) AS Overall_Avg_Runs,
           (SELECT AVG(Avg_Wickets) FROM PlayerWickets) AS Overall_Avg_Wickets
)
SELECT p.Player_Name, pr.Avg_Runs, pw.Avg_Wickets
FROM Player p
JOIN PlayerRuns pr ON p.Player_Id = pr.Player_Id
JOIN PlayerWickets pw ON p.Player_Id = pw.Player_Id
WHERE pr.Avg_Runs > (SELECT Overall_Avg_Runs FROM OverallAverages)
AND pw.Avg_Wickets > (SELECT Overall_Avg_Wickets FROM OverallAverages)
ORDER BY pr.Avg_Runs DESC, pw.Avg_Wickets DESC;
#9 Create a table rcb_record table that shows the wins and losses of RCB in an individual venue.
CREATE TABLE rcb_record AS 
SELECT v.Venue_Name, 
       COUNT(m.Match_Id) AS Total_Matches, 
       SUM(CASE WHEN m.Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') THEN 1 ELSE 0 END) AS Wins,
       SUM(CASE WHEN m.Match_Winner != (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') THEN 1 ELSE 0 END) AS Losses
FROM Matches m
JOIN Venue v ON m.Venue_Id = v.Venue_Id
WHERE m.Team_1 = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')
   OR m.Team_2 = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')
GROUP BY v.Venue_Name;
#10 What is the impact of bowling style on wickets taken?
SELECT bs.Bowling_skill, 
       COUNT(wt.Player_Out) AS Total_Wickets
FROM Wicket_Taken wt
JOIN Ball_by_Ball b 
    ON wt.Match_Id = b.Match_Id 
    AND wt.Over_Id = b.Over_Id 
    AND wt.Ball_Id = b.Ball_Id 
    AND wt.Innings_No = b.Innings_No  
JOIN Player p ON b.Bowler = p.Player_Id  
JOIN Bowling_Style bs ON p.Bowling_skill = bs.Bowling_Id  
GROUP BY bs.Bowling_skill
ORDER BY Total_Wickets DESC;
#11 Write the SQL query to provide a status of whether the performance of the team is better than the previous year's performance on the basis of the number of runs scored by the team in the season and the number of wickets taken 
WITH RCB_Performance AS (
    SELECT m.Season_Id, 
           SUM(b.Runs_Scored) AS Total_Runs, 
           COUNT(wt.Match_Id) AS Total_Wickets
    FROM Matches m
    JOIN Ball_by_Ball b ON m.Match_Id = b.Match_Id
    LEFT JOIN Wicket_Taken wt ON m.Match_Id = wt.Match_Id
    WHERE b.Team_Batting = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')
    GROUP BY m.Season_Id
),
Performance_Comparison AS (
    SELECT p.Season_Id, 
           p.Total_Runs, 
           p.Total_Wickets,
           LAG(p.Total_Runs) OVER (ORDER BY p.Season_Id) AS Prev_Season_Runs,
           LAG(p.Total_Wickets) OVER (ORDER BY p.Season_Id) AS Prev_Season_Wickets,
           CASE 
               WHEN LAG(p.Total_Runs) OVER (ORDER BY p.Season_Id) IS NULL 
               THEN 'First Season'
               WHEN p.Total_Runs > LAG(p.Total_Runs) OVER (ORDER BY p.Season_Id) 
                    AND p.Total_Wickets > LAG(p.Total_Wickets) OVER (ORDER BY p.Season_Id) 
               THEN 'Improved' 
               ELSE 'Declined' 
           END AS Performance_Status
    FROM RCB_Performance p
)
SELECT * FROM Performance_Comparison;
#12 Can you derive more KPIs for the team strategy?
#Powerplay Performance (First 6 Overs)
SELECT Season_Id, 
       AVG(Runs_Scored) AS Avg_Powerplay_Runs,
       AVG(Run_Rate) AS Avg_Powerplay_RunRate
FROM (
    SELECT m.Season_Id, 
           SUM(b.Runs_Scored) AS Runs_Scored,
           (SUM(b.Runs_Scored) / 6.0) AS Run_Rate
    FROM Ball_by_Ball b
    JOIN Matches m ON b.Match_Id = m.Match_Id
    WHERE Over_Id <= 6
    AND b.Team_Batting = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')
    GROUP BY m.Match_Id, m.Season_Id
) AS PowerplayData
GROUP BY Season_Id
ORDER BY Season_Id;
#Death Overs Strike Rate (16-20 Overs)
SELECT Season_Id, 
       AVG(Strike_Rate) AS Avg_Death_Over_Strike_Rate,
       AVG(Run_Rate) AS Avg_Death_Over_RunRate
FROM (
    SELECT m.Season_Id, 
           (SUM(b.Runs_Scored) * 100.0 / COUNT(b.Ball_Id)) AS Strike_Rate,
		    (SUM(b.Runs_Scored) / 6.0) AS Run_Rate
    FROM Ball_by_Ball b
    JOIN Matches m ON b.Match_Id = m.Match_Id
    WHERE Over_Id BETWEEN 16 AND 20
    AND b.Team_Batting = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')
    GROUP BY m.Match_Id, m.Season_Id
) AS DeathOvers
GROUP BY Season_Id
ORDER BY Season_Id;
#Death Over Economy Rate (16-20 Overs)
SELECT Season_Id, 
       AVG(Economy_Rate) AS Avg_Death_Over_Economy
FROM (
    SELECT m.Season_Id, 
           SUM(b.Runs_Scored) / (COUNT(b.Ball_Id) / 6.0) AS Economy_Rate
    FROM Ball_by_Ball b
    JOIN Matches m ON b.Match_Id = m.Match_Id
    WHERE Over_Id BETWEEN 16 AND 20
    AND b.Team_Bowling = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')
    GROUP BY m.Match_Id, m.Season_Id
) AS DeathOvers
GROUP BY Season_Id
ORDER BY Season_Id;
#13 Using SQL, write a query to find out the average wickets taken by each bowler in each venue. Also, rank the gender according to the average value.
WITH WicketsPerVenue AS (
    SELECT v.Venue_Name, 
           b.Bowler, 
           COUNT(wt.Player_Out) AS Total_Wickets,
           COUNT(DISTINCT m.Match_Id) AS Matches_Played
    FROM Wicket_Taken wt
    JOIN Ball_by_Ball b 
        ON wt.Match_Id = b.Match_Id 
        AND wt.Over_Id = b.Over_Id 
        AND wt.Ball_Id = b.Ball_Id 
        AND wt.Innings_No = b.Innings_No
    JOIN Matches m ON b.Match_Id = m.Match_Id
    JOIN Venue v ON m.Venue_Id = v.Venue_Id
    GROUP BY v.Venue_Name, b.Bowler
),
AvgWicketsByBowler AS (
    SELECT wpv.Venue_Name, 
           p.Player_Name AS Bowler_Name, 
           wpv.Total_Wickets,
           wpv.Matches_Played,
           (wpv.Total_Wickets / wpv.Matches_Played) AS Avg_Wickets_Per_Match
    FROM WicketsPerVenue wpv
    JOIN Player p ON wpv.Bowler = p.Player_Id
),
RankedBowlers AS (
   
    SELECT Venue_Name, 
           Bowler_Name, 
           Total_Wickets, 
           Matches_Played, 
           Avg_Wickets_Per_Match,
           RANK() OVER (PARTITION BY Venue_Name ORDER BY Avg_Wickets_Per_Match DESC) AS Rank_Position
    FROM AvgWicketsByBowler
)

SELECT * FROM RankedBowlers;

#14 Which of the given players have consistently performed well in past seasons? (will you use any visualization to solve the problem)

WITH PlayerBattingStats AS (
    -- Calculate total runs per player per season
    SELECT m.Season_Id, 
           b.Striker AS Player_Id, 
           SUM(b.Runs_Scored) AS Total_Runs
    FROM Ball_by_Ball b
    JOIN Matches m ON b.Match_Id = m.Match_Id
    GROUP BY m.Season_Id, b.Striker
),
BattingStats AS (
    -- Compute average runs per season
    SELECT pb.Player_Id, 
           AVG(pb.Total_Runs) AS Avg_Runs_Per_Season
    FROM PlayerBattingStats pb
    GROUP BY pb.Player_Id
),
PlayerBowlingStats AS (
    -- Calculate total wickets per player per season
    SELECT m.Season_Id, 
           b.Bowler AS Player_Id, 
           COUNT(wt.Player_Out) AS Total_Wickets
    FROM Ball_by_Ball b
    JOIN Wicket_Taken wt 
        ON b.Match_Id = wt.Match_Id 
        AND b.Over_Id = wt.Over_Id 
        AND b.Ball_Id = wt.Ball_Id 
        AND b.Innings_No = wt.Innings_No
    JOIN Matches m ON b.Match_Id = m.Match_Id
    GROUP BY m.Season_Id, b.Bowler
),
BowlingStats AS (
    -- Compute average wickets per season
    SELECT pw.Player_Id, 
           AVG(pw.Total_Wickets) AS Avg_Wickets_Per_Season
    FROM PlayerBowlingStats pw
    GROUP BY pw.Player_Id
),
CombinedStats AS (
    -- Merge batting & bowling stats for all players
    SELECT p.Player_Id, 
           p.Player_Name, 
           COALESCE(bat.Avg_Runs_Per_Season, 0) AS Avg_Runs_Per_Season, 
           COALESCE(bowl.Avg_Wickets_Per_Season, 0) AS Avg_Wickets_Per_Season
    FROM Player p
    LEFT JOIN BattingStats bat ON p.Player_Id = bat.Player_Id
    LEFT JOIN BowlingStats bowl ON p.Player_Id = bowl.Player_Id
)
-- Select only the top performers
SELECT Player_Name, 
       Avg_Runs_Per_Season, 
       Avg_Wickets_Per_Season
FROM CombinedStats
WHERE Avg_Runs_Per_Season > 30 OR Avg_Wickets_Per_Season > 1.5  -- Threshold for consistent performance
ORDER BY Avg_Runs_Per_Season DESC, Avg_Wickets_Per_Season DESC;

#15 Are there players whose performance is more suited to specific venues or conditions? (how would you present this using charts?) 
WITH BattingVenueStats AS (
    -- Calculate average runs per match for each batsman at each venue
    SELECT v.Venue_Name, 
           b.Striker AS Player_Id, 
           COUNT(DISTINCT b.Match_Id) AS Matches_Played,
           SUM(b.Runs_Scored) AS Total_Runs,
           SUM(b.Runs_Scored) / COUNT(DISTINCT b.Match_Id) AS Avg_Runs_Per_Match
    FROM Ball_by_Ball b
    JOIN Matches m ON b.Match_Id = m.Match_Id
    JOIN Venue v ON m.Venue_Id = v.Venue_Id
    WHERE b.Runs_Scored IS NOT NULL
    GROUP BY v.Venue_Name, b.Striker
),
BowlingVenueStats AS (
    -- Calculate average wickets per match for each bowler at each venue
    SELECT v.Venue_Name, 
           b.Bowler AS Player_Id, 
           COUNT(DISTINCT b.Match_Id) AS Matches_Played,
           COUNT(wt.Player_Out) AS Total_Wickets,
           COUNT(wt.Player_Out) / COUNT(DISTINCT b.Match_Id) AS Avg_Wickets_Per_Match
    FROM Ball_by_Ball b
    JOIN Wicket_Taken wt 
        ON b.Match_Id = wt.Match_Id 
        AND b.Over_Id = wt.Over_Id 
        AND b.Ball_Id = wt.Ball_Id 
        AND b.Innings_No = wt.Innings_No
    JOIN Matches m ON b.Match_Id = m.Match_Id
    JOIN Venue v ON m.Venue_Id = v.Venue_Id
    WHERE wt.Player_Out IS NOT NULL
    GROUP BY v.Venue_Name, b.Bowler
),
OverallBattingStats AS (
    -- Calculate overall batting average per player
    SELECT b.Striker AS Player_Id, 
           AVG(SUM(b.Runs_Scored) / COUNT(DISTINCT b.Match_Id)) OVER (PARTITION BY b.Striker) AS Overall_Avg_Runs
    FROM Ball_by_Ball b
    WHERE b.Runs_Scored IS NOT NULL
    GROUP BY b.Striker
),
OverallBowlingStats AS (
    -- Calculate overall bowling average per player
    SELECT b.Bowler AS Player_Id, 
           AVG(COUNT(wt.Player_Out) / COUNT(DISTINCT b.Match_Id)) OVER (PARTITION BY b.Bowler) AS Overall_Avg_Wickets
    FROM Ball_by_Ball b
    JOIN Wicket_Taken wt 
        ON b.Match_Id = wt.Match_Id 
        AND b.Over_Id = wt.Over_Id 
        AND b.Ball_Id = wt.Ball_Id 
        AND b.Innings_No = wt.Innings_No
    WHERE wt.Player_Out IS NOT NULL
    GROUP BY b.Bowler
)
-- Identify players who perform better at specific venues
SELECT p.Player_Name, 
       COALESCE(bv.Venue_Name, wb.Venue_Name) AS Venue_Name, 
       COALESCE(bv.Avg_Runs_Per_Match, 0) AS Avg_Runs_Per_Match, 
       ob.Overall_Avg_Runs, 
       COALESCE(wb.Avg_Wickets_Per_Match, 0) AS Avg_Wickets_Per_Match, 
       ow.Overall_Avg_Wickets
FROM Player p
LEFT JOIN BattingVenueStats bv ON p.Player_Id = bv.Player_Id
LEFT JOIN BowlingVenueStats wb ON p.Player_Id = wb.Player_Id
LEFT JOIN OverallBattingStats ob ON p.Player_Id = ob.Player_Id
LEFT JOIN OverallBowlingStats ow ON p.Player_Id = ow.Player_Id
WHERE COALESCE(bv.Venue_Name, wb.Venue_Name) IS NOT NULL  -- Remove only NULL Venue Names
ORDER BY Venue_Name, Avg_Runs_Per_Match DESC, Avg_Wickets_Per_Match DESC;

#1. How does the toss decision affect the result of the match? (whichvisualizations could be used to present your answer better) And is the impact limited to only specific venues?
SELECT t.Toss_Name,
COUNT(m.Match_Id) AS Total_Matches,
SUM(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1 ELSE 0 END) AS Matches_Won,
(SUM(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1 ELSE 0 END) * 100.0 / COUNT(m.Match_Id))
AS Win_Percentage
FROM matches m
JOIN toss_decision t ON m.Toss_Decide = t.Toss_Id
GROUP BY t.Toss_Name;
#Venue-Specific Toss Impact

SELECT v.Venue_Name, t.Toss_Name,
COUNT(m.Match_Id) AS Total_Matches,SUM(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1 ELSE 0 END) AS Matches_Won,
(SUM(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1 ELSE 0 END) * 100.0 / COUNT(m.Match_Id))
AS Win_Percentage
FROM matches m
JOIN toss_decision t ON m.Toss_Decide = t.Toss_Id
JOIN venue v ON m.Venue_Id = v.Venue_Id
GROUP BY v.Venue_Name, t.Toss_Name
ORDER BY v.Venue_Name, Win_Percentage DESC;

#3. What are some of the parameters that should be focused on while selecting the players?

SELECT
p.Player_Name,
-- Batting Stats
COUNT(DISTINCT b.Match_Id) AS Matches_Batted,
SUM(b.Runs_Scored) AS Total_Runs,
ROUND(AVG(b.Runs_Scored), 2) AS Avg_Runs_Per_Ball,
ROUND(SUM(b.Runs_Scored) * 100.0 / COUNT(*), 2) AS Batting_Strike_Rate,
SUM(CASE WHEN b.Runs_Scored = 4 THEN 1 ELSE 0 END) AS Fours,
SUM(CASE WHEN b.Runs_Scored = 6 THEN 1 ELSE 0 END) AS Sixes,
-- Bowling Stats
COUNT(DISTINCT w.Match_Id) AS Matches_Bowled,
COUNT(w.Player_Out) AS Total_Wickets
FROM Player p
LEFT JOIN Ball_by_Ball b ON p.Player_Id = b.Striker
LEFT JOIN Wicket_Taken w ON p.Player_Id = w.Player_Out
GROUP BY p.Player_Id
ORDER BY Total_Runs DESC
LIMIT 20;

#4.#Which players offer versatility in their skills and can contribute effectively with both bat and ball? (can you visualize the data for the same)
WITH PlayerBattingStats AS (
    /* 1) Calculate total runs for each player in each season */
    SELECT 
        m.Season_Id,
        b.Striker AS Player_Id,
        SUM(b.Runs_Scored) AS Total_Runs
    FROM ball_by_ball b
    JOIN matches m ON b.Match_Id = m.Match_Id
    GROUP BY m.Season_Id, b.Striker
),

BattingStats AS (
    /* 2) Compute average runs per season across all seasons for each player */
    SELECT 
        pb.Player_Id, 
        ROUND(AVG(pb.Total_Runs), 2) AS Avg_Runs_Per_Season
    FROM PlayerBattingStats pb
    GROUP BY pb.Player_Id
),

PlayerBowlingStats AS (
    /* 3) Calculate total wickets for each bowler in each season */
    SELECT 
        m.Season_Id,
        b.Bowler AS Player_Id,
        COUNT(wt.Player_Out) AS Total_Wickets
    FROM ball_by_ball b
    JOIN wicket_taken wt
        ON  b.Match_Id   = wt.Match_Id
        AND b.Over_Id    = wt.Over_Id
        AND b.Ball_Id    = wt.Ball_Id
        AND b.Innings_No = wt.Innings_No
    JOIN matches m ON b.Match_Id = m.Match_Id
    GROUP BY m.Season_Id, b.Bowler
),

BowlingStats AS (
    /* 4) Compute average wickets per season across all seasons for each bowler */
    SELECT 
        pw.Player_Id,
        ROUND(AVG(pw.Total_Wickets), 2) AS Avg_Wickets_Per_Season
    FROM PlayerBowlingStats pw
    GROUP BY pw.Player_Id
),

CombinedStats AS (
    /* 5) Merge batting & bowling stats for all players */
    SELECT 
        p.Player_Id, 
        p.Player_Name,
        COALESCE(bat.Avg_Runs_Per_Season, 0) AS Avg_Runs_Per_Season,
        COALESCE(bowl.Avg_Wickets_Per_Season, 0) AS Avg_Wickets_Per_Season
    FROM player p
    LEFT JOIN BattingStats bat  ON p.Player_Id = bat.Player_Id
    LEFT JOIN BowlingStats bowl ON p.Player_Id = bowl.Player_Id
),

OverallAverages AS (
    /* 6) Calculate overall average runs & wickets across all players */
    SELECT 
        ROUND(AVG(Avg_Runs_Per_Season), 2) AS Overall_Avg_Runs,
        ROUND(AVG(Avg_Wickets_Per_Season), 2) AS Overall_Avg_Wickets
    FROM CombinedStats
)

/* 7) Select Only the Best All-Rounders */
SELECT 
    c.Player_Name,
    c.Avg_Runs_Per_Season,
    c.Avg_Wickets_Per_Season
FROM CombinedStats c
CROSS JOIN OverallAverages oa
WHERE c.Avg_Runs_Per_Season    > oa.Overall_Avg_Runs
  AND c.Avg_Wickets_Per_Season > oa.Overall_Avg_Wickets
ORDER BY (c.Avg_Runs_Per_Season + c.Avg_Wickets_Per_Season) DESC
LIMIT 10;  -- Only top 10 best all-rounders

#5. Are there players whose presence positively influences the morale performance of the team? (justify your answer usingvisualization)
WITH PlayerMatches AS (
-- Count total UNIQUE matches played by each player
SELECT
pm.Player_Id,
COUNT(DISTINCT pm.Match_Id) AS Matches_Played
FROM player_match pm
GROUP BY pm.Player_Id
),
PlayerWinStats AS (
-- Count matches where the player's team won
SELECT
pm.Player_Id,
COUNT(DISTINCT pm.Match_Id) AS Matches_Won
FROM player_match pm
JOIN matches m ON pm.Match_Id = m.Match_Id
WHERE m.Match_Winner = pm.Team_Id -- Only count if the player's team won
GROUP BY pm.Player_Id
),
TeamMatches AS (
-- Count total UNIQUE matches played by each team
SELECT
Team_1 AS Team_Id, COUNT(DISTINCT Match_Id) AS Matches_Played
FROM matches
GROUP BY Team_1
UNION ALL
SELECT
Team_2 AS Team_Id, COUNT(DISTINCT Match_Id) AS Matches_Played
FROM matches
GROUP BY Team_2
),
TeamWins AS (
-- Count matches where the team won
SELECT
Match_Winner AS Team_Id, COUNT(DISTINCT Match_Id) AS Matches_Won
FROM matches
WHERE Match_Winner IS NOT NULL
GROUP BY Match_Winner
),
PlayerImpact AS (
-- Compute Win % with and without player
SELECT
p.Player_Name,
ROUND((pw.Matches_Won * 100.0 / NULLIF(pm.Matches_Played, 0)), 2) AS Win_Percentage_With_Player,
ROUND((COALESCE(tw.Matches_Won, 0) * 100.0 / NULLIF(tm.Matches_Played, 0)), 2) AS
Win_Percentage_Without_Player,
ROUND((pw.Matches_Won * 100.0 / NULLIF(pm.Matches_Played, 0)) -
(COALESCE(tw.Matches_Won, 0) * 100.0 / NULLIF(tm.Matches_Played, 0)), 2) AS Impact_Difference
FROM PlayerWinStats pw
JOIN PlayerMatches pm ON pw.Player_Id = pm.Player_Id
LEFT JOIN TeamWins tw ON pw.Player_Id = tw.Team_Id -- Left Join to handle missing cases
LEFT JOIN TeamMatches tm ON tw.Team_Id = tm.Team_Id
JOIN player p ON pw.Player_Id = p.Player_Id
WHERE pm.Matches_Played > 10 -- Only include players with enough matches
)
-- Select only unique players
SELECT DISTINCT Player_Name,
Win_Percentage_With_Player,
Win_Percentage_Without_Player,
Impact_Difference
FROM PlayerImpact
WHERE Impact_Difference IS NOT NULL
ORDER BY Impact_Difference DESC
LIMIT 10;

-- Step 1: Get Win Percentage With Each RCB Player
WITH Win_With_Player AS (
    SELECT pm.Player_Id, 
           COUNT(*) AS Matches_Played, 
           SUM(CASE WHEN m.Match_Winner = pm.Team_Id THEN 1 ELSE 0 END) AS Matches_Won,
           (SUM(CASE WHEN m.Match_Winner = pm.Team_Id THEN 1 ELSE 0 END) * 100.0 / COUNT(*)) AS Win_Percentage_With_Player
    FROM Player_Match pm
    JOIN Matches m ON pm.Match_Id = m.Match_Id
    WHERE pm.Team_Id = 2  -- Filtering for RCB players
    GROUP BY pm.Player_Id
),

-- Step 2: Get Win Percentage Without Each RCB Player
Win_Without_Player AS (
    SELECT pm.Player_Id,
           COUNT(DISTINCT m.Match_Id) AS Matches_Without_Player,
           SUM(CASE WHEN m.Match_Winner IS NOT NULL AND m.Match_Winner != pm.Team_Id THEN 1 ELSE 0 END) AS Matches_Won_Without_Player,
           (SUM(CASE WHEN m.Match_Winner IS NOT NULL AND m.Match_Winner != pm.Team_Id THEN 1 ELSE 0 END) * 100.0 / COUNT(DISTINCT m.Match_Id)) AS Win_Percentage_Without_Player
    FROM Matches m
    JOIN Player_Match pm ON m.Match_Id = pm.Match_Id
    WHERE pm.Team_Id = 2  -- Filtering for RCB players
    AND m.Match_Winner IS NOT NULL
    GROUP BY pm.Player_Id
)

-- Step 3: Combine Both Results and Add Player Names
SELECT p.Player_Name, 
       wwp.Player_Id, 
       wwp.Matches_Played, 
       wwp.Matches_Won, 
       wwp.Win_Percentage_With_Player,
       wwp.Matches_Played - wwp.Matches_Won AS Matches_Lost_With_Player,
       wop.Matches_Without_Player, 
       wop.Matches_Won_Without_Player,
       wop.Win_Percentage_Without_Player,
       (wwp.Win_Percentage_With_Player - wop.Win_Percentage_Without_Player) AS Impact_Difference
FROM Win_With_Player wwp
JOIN Win_Without_Player wop ON wwp.Player_Id = wop.Player_Id
JOIN Player p ON wwp.Player_Id = p.Player_Id
ORDER BY Impact_Difference DESC;

-- Get RCB Team ID
WITH RCB_Team AS (
    SELECT Team_Id FROM Team WHERE Team_Name LIKE '%Bangalore%' OR Team_Name LIKE '%RCB%'
),

-- Get RCB Home Venue ID
RCB_Home_Venue AS (
    SELECT Venue_Id FROM Venue WHERE Venue_Name LIKE '%Bangalore%' OR Venue_Name LIKE '%Chinnaswamy%'
),

-- Get RCB Match Performance (Home vs Away)
RCB_Match_Performance AS (
    SELECT 
        m.Match_Id, 
        m.Venue_Id, 
        v.Venue_Name, 
        m.Match_Winner, 
        t.Team_Name AS Winner_Team,
        CASE 
            WHEN m.Venue_Id = (SELECT Venue_Id FROM RCB_Home_Venue) THEN 'Home' 
            ELSE 'Away' 
        END AS Match_Type,
        CASE 
            WHEN m.Match_Winner = (SELECT Team_Id FROM RCB_Team) THEN 1 
            ELSE 0 
        END AS RCB_Win
    FROM Matches m
    JOIN Venue v ON m.Venue_Id = v.Venue_Id
    JOIN Team t ON m.Match_Winner = t.Team_Id
    WHERE m.Team_1 = (SELECT Team_Id FROM RCB_Team) 
       OR m.Team_2 = (SELECT Team_Id FROM RCB_Team)
),

-- Get RCB Batting Performance (Home vs Away)
RCB_Batting AS (
    SELECT 
        b.Match_Id, 
        b.Striker AS Player_Id, 
        p.Player_Name, 
        m.Venue_Id, 
        v.Venue_Name, 
        SUM(b.Runs_Scored) AS Total_Runs,
        CASE 
            WHEN m.Venue_Id = (SELECT Venue_Id FROM RCB_Home_Venue) THEN 'Home' 
            ELSE 'Away' 
        END AS Match_Type
    FROM Ball_by_Ball b
    JOIN Matches m ON b.Match_Id = m.Match_Id
    JOIN Venue v ON m.Venue_Id = v.Venue_Id
    JOIN Player p ON b.Striker = p.Player_Id
    WHERE m.Team_1 = (SELECT Team_Id FROM RCB_Team) 
       OR m.Team_2 = (SELECT Team_Id FROM RCB_Team)
    GROUP BY b.Match_Id, b.Striker, m.Venue_Id
),

-- Get RCB Bowling Performance (Home vs Away)
RCB_Bowling AS (
    SELECT 
        b.Match_Id, 
        b.Bowler AS Player_Id, 
        p.Player_Name, 
        m.Venue_Id, 
        v.Venue_Name, 
        COUNT(w.Player_Out) AS Total_Wickets,
        CASE 
            WHEN m.Venue_Id = (SELECT Venue_Id FROM RCB_Home_Venue) THEN 'Home' 
            ELSE 'Away' 
        END AS Match_Type
    FROM Ball_by_Ball b
    JOIN Matches m ON b.Match_Id = m.Match_Id
    JOIN Venue v ON m.Venue_Id = v.Venue_Id
    JOIN Player p ON b.Bowler = p.Player_Id
    JOIN Wicket_Taken w ON b.Match_Id = w.Match_Id 
       AND b.Over_Id = w.Over_Id 
       AND b.Ball_Id = w.Ball_Id
    WHERE m.Team_1 = (SELECT Team_Id FROM RCB_Team) 
       OR m.Team_2 = (SELECT Team_Id FROM RCB_Team)
    GROUP BY b.Match_Id, b.Bowler, m.Venue_Id
)

-- Final Select Statements to Get Insights
SELECT 
    'Match Performance' AS Category,
    Match_Type, 
    COUNT(*) AS Total_Matches, 
    SUM(RCB_Win) AS Wins,
    ROUND((SUM(RCB_Win) * 100.0) / COUNT(*), 2) AS Win_Percentage
FROM RCB_Match_Performance
GROUP BY Match_Type

UNION ALL

SELECT 
    'Batting Performance' AS Category,
    Match_Type,
    COUNT(DISTINCT Player_Name) AS Total_Players,
    SUM(Total_Runs) AS Total_Runs,
    ROUND(AVG(Total_Runs), 2) AS Avg_Runs
FROM RCB_Batting
GROUP BY Match_Type

UNION ALL

SELECT 
    'Bowling Performance' AS Category,
    Match_Type,
    COUNT(DISTINCT Player_Name) AS Total_Players,
    SUM(Total_Wickets) AS Total_Wickets,
    ROUND(AVG(Total_Wickets), 2) AS Avg_Wickets
FROM RCB_Bowling
GROUP BY Match_Type;


SELECT Season_Id, COUNT(*) as Total_Matches,
       SUM(CASE WHEN Match_Winner = 2 THEN 1 ELSE 0 END) as Wins,
       SUM(CASE WHEN Match_Winner != 2 AND Match_Winner IS NOT NULL THEN 1 ELSE 0 END) as Losses
FROM Matches
WHERE Team_1 = 2 OR Team_2 = 2
GROUP BY Season_Id
ORDER BY Season_Id DESC;

SELECT m.Season_Id, p.Player_Name, COUNT(DISTINCT m.Match_Id) as Matches_Played,
       SUM(bb.Runs_Scored) as Total_Runs,
       ROUND(SUM(bb.Runs_Scored) / COUNT(DISTINCT m.Match_Id), 2) as Average_Score,
       SUM(CASE WHEN bb.Runs_Scored >= 50 THEN 1 ELSE 0 END) as Fifties,
       SUM(CASE WHEN bb.Runs_Scored >= 100 THEN 1 ELSE 0 END) as Centuries
FROM Ball_by_Ball bb
JOIN Matches m ON bb.Match_Id = m.Match_Id
JOIN Player_Match pm ON bb.Match_Id = pm.Match_Id AND bb.Striker = pm.Player_Id
JOIN Player p ON pm.Player_Id = p.Player_Id
WHERE pm.Team_Id = 2
GROUP BY m.Season_Id, p.Player_Name
ORDER BY m.Season_Id DESC, Total_Runs DESC;

SELECT m.Season_Id, p.Player_Name, COUNT(DISTINCT bb.Match_Id) as Matches_Played,
       COUNT(bb.Bowler) as Balls_Bowled,
       SUM(bb.Runs_Scored) as Runs_Conceded,
       COUNT(wt.Player_Out) as Wickets,
       ROUND((SUM(bb.Runs_Scored) * 6.0) / COUNT(bb.Bowler), 2) as Economy_Rate
FROM Ball_by_Ball bb
JOIN Matches m ON bb.Match_Id = m.Match_Id
JOIN Player_Match pm ON bb.Match_Id = pm.Match_Id AND bb.Bowler = pm.Player_Id
JOIN Player p ON pm.Player_Id = p.Player_Id
LEFT JOIN Wicket_Taken wt ON bb.Match_Id = wt.Match_Id AND bb.Over_Id = wt.Over_Id AND bb.Ball_Id = wt.Ball_Id
WHERE pm.Team_Id = 2
GROUP BY m.Season_Id, p.Player_Name
ORDER BY m.Season_Id DESC, Wickets DESC;

SELECT m.Season_Id, p.Player_Name, COUNT(bb.Bowler) as Balls_Bowled,
       SUM(bb.Runs_Scored) as Runs_Conceded,
       COUNT(wt.Player_Out) as Wickets,
       ROUND((SUM(bb.Runs_Scored) * 6.0) / COUNT(bb.Bowler), 2) as Economy_Rate
FROM Ball_by_Ball bb
JOIN Matches m ON bb.Match_Id = m.Match_Id
JOIN Player_Match pm ON bb.Match_Id = pm.Match_Id AND bb.Bowler = pm.Player_Id
JOIN Player p ON pm.Player_Id = p.Player_Id
LEFT JOIN Wicket_Taken wt ON bb.Match_Id = wt.Match_Id AND bb.Over_Id = wt.Over_Id AND bb.Ball_Id = wt.Ball_Id
WHERE pm.Team_Id = 2 AND bb.Over_Id BETWEEN 16 AND 20
GROUP BY m.Season_Id, p.Player_Name
ORDER BY m.Season_Id DESC, Economy_Rate ASC;

SELECT m.Season_Id, v.Venue_Name, 
       SUM(CASE WHEN m.Match_Winner = 2 THEN 1 ELSE 0 END) as Wins,
       COUNT(*) as Total_Matches,
       ROUND((SUM(CASE WHEN m.Match_Winner = 2 THEN 1 ELSE 0 END) * 100.0) / COUNT(*), 2) as Win_Percentage
FROM Matches m
JOIN Venue v ON m.Venue_Id = v.Venue_Id
WHERE m.Team_1 = 2 OR m.Team_2 = 2
GROUP BY m.Season_Id, v.Venue_Name
ORDER BY m.Season_Id DESC, Win_Percentage DESC;

SELECT Team_Id, Team_Name FROM Team WHERE Team_Name LIKE '%Delhi%';

SELECT 
    p.Player_Name,
    
    -- Batting Stats
    COUNT(DISTINCT b.Match_Id) AS Matches_Batted,
    SUM(b.Runs_Scored) AS Total_Runs,
    ROUND(AVG(b.Runs_Scored), 2) AS Avg_Runs_Per_Ball,
    ROUND(SUM(b.Runs_Scored) * 100.0 / COUNT(*), 2) AS Batting_Strike_Rate,
    SUM(CASE WHEN b.Runs_Scored = 4 THEN 1 ELSE 0 END) AS Fours,
    SUM(CASE WHEN b.Runs_Scored = 6 THEN 1 ELSE 0 END) AS Sixes,

    -- Bowling Stats
    COUNT(DISTINCT w.Match_Id) AS Matches_Bowled,
    COUNT(w.Player_Out) AS Total_Wickets

FROM Player p

LEFT JOIN Ball_by_Ball b ON p.Player_Id = b.Striker
LEFT JOIN Wicket_Taken w ON p.Player_Id = w.Player_Out

GROUP BY p.Player_Id
ORDER BY Total_Runs DESC
LIMIT 20;


SELECT 
    	p.Player_Name,
   	 SUM(bb.Runs_Scored) AS Total_Runs,
  	  COUNT(bb.Ball_Id) AS Total_Balls,
   	 SUM(CASE WHEN bb.Runs_Scored >= 50 THEN 1 ELSE 0 END) AS Fifties,
    	SUM(CASE WHEN bb.Runs_Scored >= 100 THEN 1 ELSE 0 END) AS Centuries,
    	AVG(bb.Runs_Scored) AS Avg_Runs
FROM Player p
JOIN Player_Match pm ON p.Player_Id = pm.Player_Id
JOIN Ball_by_Ball bb ON bb.Striker = p.Player_Id
WHERE pm.Team_Id = 2
GROUP BY p.Player_Name
ORDER BY Total_Runs DESC;

SELECT 
    p.Player_Name,
    COUNT(*) AS Total_Wickets,
    SUM(bb.Runs_Scored) / COUNT(bb.Ball_Id) AS Economy_Rate,
    AVG(wt.Match_Id) AS Wickets_Per_Match
FROM Player p
JOIN Player_Match pm ON p.Player_Id = pm.Player_Id
JOIN Wicket_Taken wt ON wt.Match_Id = pm.Match_Id
JOIN Ball_by_Ball bb ON bb.Bowler = p.Player_Id
WHERE pm.Team_Id = 2
GROUP BY p.Player_Name
ORDER BY Total_Wickets DESC;




	
with Player_Strike_Rate as(
select 
    P.Player_Name,
    avg(bb.Runs_Scored) as Avg_runs,
    Sum(bb.Runs_Scored) as total_player_run,
    count(bb.Ball_Id) as total_ball
from Player P
join Player_Match PM
	on PM.Player_Id = P.Player_Id
join Ball_by_Ball bb
	on bb.Match_Id=PM.Match_Id
	group by P.Player_Name,p.batting_hand
    order by total_player_run desc
)
    
select Player_Name,
	(total_player_run/total_ball)*100 as Strike_Rate,
    Avg_runs
from Player_Strike_Rate order by Strike_Rate desc;

WITH cte AS (
    SELECT 
        p.Player_Name,
        COUNT(*) AS Wickets
    FROM Player_Match pm
    JOIN Wicket_Taken wt ON pm.Match_Id = wt.Match_Id
    JOIN Matches m ON m.Match_Id = pm.Match_Id
    JOIN Ball_by_Ball bb ON bb.Match_Id = pm.Match_Id  
    JOIN Player p ON p.Player_Id = pm.Player_Id
    JOIN Out_Type ot ON ot.Out_Id = wt.Kind_Out
    GROUP BY p.Player_Name
)
SELECT 
    Player_Name,
    Wickets
FROM cte
ORDER BY Wickets DESC;







