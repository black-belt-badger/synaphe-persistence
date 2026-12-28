module Main (main) where

import System.Environment (getArgs)
import qualified Synaphe as S
import Synaphe.Persistence
import Synaphe.Storage
import Synaphe.Storage.Backend (Backend(..))
import Synaphe.Storage.Program

review :: Spec Integer () Bool () String Bool
review = Spec definition bind (unframe "draft") (unframe "decision")
  (frame "decision") (frame "state") (frame "action") (frame "error") (frame "result")
  where
    bind draft = Start (StartKey "example" "review" (frame "id" draft))
      (formatOf review) (frame "draft" draft) []
    definition = S.Workflow (S.Definition "draft-review" 1)
      (\_ _ -> Right (S.Await () [S.Listen (S.Label "review")]))
      (\_ _ event -> case event of
         S.Signalled _ answer -> Right (S.Complete answer)
         _ -> Left "unexpected input")
      S.noSettlement (const (S.Policy S.MustResolve S.NoRepeat))

main :: IO ()
main = do
  args <- getArgs
  let authority = Authority "review-example"
      epoch = Epoch 1
      backend = Backend authority epoch [Program review]
      start = identify review 7
      request name = Request authority epoch (OpId name)
  case args of
    ["start",file] -> do
      Right db <- initialize file backend Manual
      Applied (Created rid) <- submit (storage db) (request "start" (StartOrLoad start))
      putStrLn ("Waiting for a reviewer on " ++ show rid)
    ["approve",file] -> do
      Right db <- reopen file backend Manual
      let port = storage db
      Right (Found rid) <- observe port (Business start)
      let env = Envelope rid (Message "example" "reviewer" "7")
                  (LiveSignal (S.Label "review")) (putEvent review True)
      admission <- submit port (request "approval" (Admit env))
      case admission of
        Applied (Inserted _) -> pure ()
        Replayed (Inserted _) -> pure ()
        _ -> fail "cannot admit review"
      Right (Found pending) <- observe port (NextPlan rid)
      case pending of
        Just plan -> do
          Applied (Saved (Accepted _)) <- submit port (request "publish-approval" (Publish plan))
          pure ()
        Nothing -> pure ()
      Right (Found image) <- observe port (ByRun rid)
      if status image == Completed (putResult review True)
        then putStrLn ("Approved at " ++ show (workflowRev image))
        else fail "review is incomplete"
    _ -> fail "usage: sqlite-review (start|approve) FILE"
