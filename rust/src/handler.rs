#[cfg(not(target_family = "wasm"))]
mod native {
    use flutter_rust_bridge::for_generated::SimpleThreadPool;
    use flutter_rust_bridge::DefaultHandler;

    pub type AppHandler = DefaultHandler<SimpleThreadPool>;

    pub fn create_handler() -> AppHandler {
        DefaultHandler::new_simple(Default::default())
    }
}

#[cfg(target_family = "wasm")]
mod web {
    use std::future::Future;

    use flutter_rust_bridge::for_generated::{
        BaseCodec, BaseThreadPool, Channel, ErrorListener, Executor, HandlerError,
        NoOpErrorListener, Rust2DartMessageTrait, SimpleAsyncRuntime, SimpleExecutor,
        SimpleHandler, TaskContext, TaskInfo, TaskRetFutTrait, TransferClosure,
    };
    use flutter_rust_bridge::for_generated::wasm_bindgen::JsValue;

    /// Placeholder thread pool that is never called because [`MainThreadWebExecutor`]
    /// runs `execute_normal` directly on the main thread instead of spawning Web Workers.
    pub struct NoopWebThreadPool;

    impl BaseThreadPool for NoopWebThreadPool {
        fn execute(&self, _closure: TransferClosure<JsValue>) {
            unreachable!("MainThreadWebExecutor runs normal tasks directly on the main thread");
        }
    }

    /// Executor for single-threaded WebAssembly builds without `+atomics` / `SharedArrayBuffer`.
    ///
    /// Runs `execute_normal` synchronously on the main thread and posts the encoded result
    /// back through Dart's `MessagePort` (`MessageChannel`), avoiding `WorkerPool`.
    pub struct MainThreadWebExecutor {
        inner: SimpleExecutor<NoOpErrorListener, NoopWebThreadPool, SimpleAsyncRuntime>,
    }

    impl MainThreadWebExecutor {
        fn new() -> Self {
            Self {
                inner: SimpleExecutor::new(
                    NoOpErrorListener,
                    NoopWebThreadPool,
                    SimpleAsyncRuntime,
                ),
            }
        }
    }

    impl Executor for MainThreadWebExecutor {
        fn execute_normal<Rust2DartCodec, TaskFn>(&self, task_info: TaskInfo, task: TaskFn)
        where
            TaskFn: FnOnce(TaskContext) -> Result<Rust2DartCodec::Message, Rust2DartCodec::Message>
                + Send
                + 'static,
            Rust2DartCodec: BaseCodec,
        {
            let port = task_info.port.expect("normal task requires a MessagePort");
            let ret = task(TaskContext::new());
            let msg = match ret {
                Ok(result) => result,
                Err(error) => {
                    NoOpErrorListener.on_error(HandlerError::CustomError);
                    error
                }
            };
            let _ = Channel::new(port).post(msg.into_dart_abi());
        }

        fn execute_sync<Rust2DartCodec, SyncTaskFn>(
            &self,
            task_info: TaskInfo,
            sync_task: SyncTaskFn,
        ) -> Rust2DartCodec::Message
        where
            SyncTaskFn: FnOnce() -> Result<Rust2DartCodec::Message, Rust2DartCodec::Message>,
            Rust2DartCodec: BaseCodec,
        {
            self.inner
                .execute_sync::<Rust2DartCodec, _>(task_info, sync_task)
        }

        fn execute_async<Rust2DartCodec, TaskFn, TaskRetFut>(
            &self,
            task_info: TaskInfo,
            task: TaskFn,
        ) where
            TaskFn: FnOnce(TaskContext) -> TaskRetFut + Send + 'static,
            TaskRetFut: Future<Output = Result<Rust2DartCodec::Message, Rust2DartCodec::Message>>
                + TaskRetFutTrait,
            Rust2DartCodec: BaseCodec,
        {
            self.inner
                .execute_async::<Rust2DartCodec, _, _>(task_info, task);
        }
    }

    pub type AppHandler = SimpleHandler<MainThreadWebExecutor, NoOpErrorListener>;

    pub fn create_handler() -> AppHandler {
        SimpleHandler::new(MainThreadWebExecutor::new(), NoOpErrorListener)
    }
}

#[cfg(not(target_family = "wasm"))]
pub use native::{create_handler, AppHandler};
#[cfg(target_family = "wasm")]
pub use web::{create_handler, AppHandler};
