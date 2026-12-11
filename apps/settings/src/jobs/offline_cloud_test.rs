//! Windows 设置不依赖云客户端；旧测试连接动作直接拒绝。
use bamboo_slip::Waker;
use qingjian_predict::PredictConfig;

#[derive(Default)]
pub struct CloudTest;

impl CloudTest {
    pub fn running(&self) -> bool {
        false
    }

    pub fn start(&mut self, _config: &PredictConfig, _waker: Option<Waker>) -> Result<(), String> {
        Err("Cloud requests are unavailable in the offline edition".to_owned())
    }

    pub fn finish(&mut self) -> Option<String> {
        None
    }
}

#[test]
fn offline_cloud_cannot_start() {
    let mut job = CloudTest;
    assert!(job.start(&PredictConfig::default(), None).is_err());
    assert!(!job.running());
    assert!(job.finish().is_none());
}
