import localUnitTest from './LocalUnit.test';
import featureExtractorTest from './FeatureExtractor.test';
import sceneClassifierTest from './SceneClassifier.test';
import resultDedupTest from './ResultDedup.test';
import taskAndDemoTest from './TaskAndDemo.test';
import feedbackStateTest from './FeedbackState.test';
import ttsServiceTest from './TtsService.test';
import vibrationCoreTest from './VibrationCore.test';

export default function testsuite() {
  localUnitTest();
  featureExtractorTest();
  sceneClassifierTest();
  resultDedupTest();
  taskAndDemoTest();
  feedbackStateTest();
  ttsServiceTest();
  vibrationCoreTest();
}
